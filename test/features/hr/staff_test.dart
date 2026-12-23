import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/features/hr/data/staff_repository.dart';
import 'package:argos_app/features/hr/models/staff.dart';
import 'package:argos_app/features/hr/presentation/pages/evaluations_pages.dart';
import 'package:argos_app/features/hr/presentation/pages/requests_pages.dart';
import 'package:argos_app/features/hr/presentation/pages/roster_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/harness.dart';
import '../notifications/inbox_test.dart' show signedIn;

String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _nextWeekday(int weekday) {
  final t = DateTime.now();
  final today = DateTime(t.year, t.month, t.day);
  return today.add(Duration(days: ((weekday - today.weekday) % 7) + 7));
}

Future<void> _pump(WidgetTester tester, String email, Widget page) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(now: DateTime.now());
  late ProviderContainer c;
  await tester.runAsync(() async => c = await signedIn(harness, email));
  await tester.pumpWidget(UncontrolledProviderScope(container: c, child: MaterialApp(home: page)));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('mis turnos: cuatro semanas con descanso, asueto y nota', () async {
    final c = await signedIn(Harness(now: DateTime.now()), 'ana@argos.demo');
    final roster = await c.read(staffRepositoryProvider).myRoster();
    expect(roster.days, hasLength(28));
    expect(roster.days.where((d) => d.kind == 'rest'), isNotEmpty);
    expect(roster.days.where((d) => d.label == 'Asueto'), hasLength(1));
    expect(roster.days.where((d) => d.note != null), hasLength(1));
  });

  test('vacaciones: pide, descuenta del saldo y la supervisora aprueba', () async {
    final harness = Harness(now: DateTime.now());
    final ana = await signedIn(harness, 'ana@argos.demo');
    final repo = ana.read(staffRepositoryProvider);
    final before = await repo.vacationBalance();
    final mon = _nextWeekday(DateTime.monday);
    final r = await repo.createRequest({'type': 'vacation', 'starts_on': _iso(mon), 'ends_on': _iso(mon.add(const Duration(days: 2)))});
    expect(r.status, 'pending');
    expect(r.days, 3);
    expect(r.canCancel, isTrue);
    expect((await repo.vacationBalance()).available, before.available - 3);

    await expectLater(
      repo.createRequest({'type': 'vacation', 'starts_on': _iso(mon), 'ends_on': _iso(mon.add(const Duration(days: 60)))}),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 422)),
    );

    final sofia = await signedIn(harness, 'sofia@argos.demo');
    final pending = await sofia.read(staffRepositoryProvider).requests(mine: false, status: 'pending');
    final mine = pending.firstWhere((x) => x.id == r.id);
    expect(mine.canApprove, isTrue);
    final approved = await sofia.read(staffRepositoryProvider).approve(r.id);
    expect(approved.status, 'approved');
  });

  test('cambio de turno: Ana acepta el que le pidió Marta', () async {
    final c = await signedIn(Harness(now: DateTime.now()), 'ana@argos.demo');
    final repo = c.read(staffRepositoryProvider);
    final list = await repo.requests();
    final swap = list.firstWhere((r) => r.canRespond);
    expect(swap.type, 'shift_swap');
    final after = await repo.respond(swap.id, accept: true);
    expect(after.status, 'pending');
  });

  test('evaluación: la supervisora la llena con el formato de ARGOS y Ana da acuse', () async {
    final harness = Harness(now: DateTime.now());
    final sofia = await signedIn(harness, 'sofia@argos.demo');
    final repo = sofia.read(staffRepositoryProvider);
    final templates = await repo.evaluationTemplates();
    expect(templates.map((t) => t.name), contains('Calidad de limpieza'));
    final cleaning = templates.firstWhere((t) => t.name == 'Calidad de limpieza');
    final def = cleaning.definition;
    // Todo en 5 menos uno en 1: 56 de 60.
    final answers = {
      for (final (i, item) in def.items.where((i) => i.type == 'rating').indexed)
        item.id: EvalAnswer(itemId: item.id, value: i == 0 ? 1 : 5),
    };
    final local = def.result(answers);
    expect((local.score, local.max), (56, 60));

    final people = await repo.evaluationPeople();
    final ana = people.firstWhere((p) => p.fullName == 'Ana López');
    final e = await repo.createEvaluation(
      templateId: cleaning.id,
      employeeId: ana.employeeId,
      evaluatedOn: _iso(DateTime.now()),
      answers: answers.values.toList(),
    );
    expect((e.score, e.maxScore, e.resultLabel), (56, 60, local.band?.label));

    final anaRepo = (await signedIn(harness, 'ana@argos.demo')).read(staffRepositoryProvider);
    final mine = await anaRepo.evaluations(mine: true);
    final weekly = mine.firstWhere((x) => x.pendingAck);
    final acked = await anaRepo.acknowledgeEvaluation(weekly.id, 'Gracias');
    expect(acked.acknowledgedAt, isNotNull);
    expect(acked.canAcknowledge, isFalse);
  });

  testWidgets('Mis turnos carga sin desbordes', (tester) async {
    await _pump(tester, 'ana@argos.demo', const RosterPage());
    expect(find.text('Mis turnos'), findsOneWidget);
  });

  testWidgets('Solicitudes carga sin desbordes', (tester) async {
    await _pump(tester, 'ana@argos.demo', const RequestsPage());
    expect(find.text('TE PIDEN CAMBIAR TURNO · 1'), findsOneWidget);
  });

  testWidgets('Nueva solicitud carga sin desbordes', (tester) async {
    await _pump(tester, 'ana@argos.demo', const NewRequestPage());
    expect(find.text('Enviar solicitud'), findsOneWidget);
  });

  testWidgets('Evaluaciones de Ana carga sin desbordes', (tester) async {
    await _pump(tester, 'ana@argos.demo', const EvaluationsPage());
    expect(find.text('Desempeño semanal'), findsOneWidget);
  });

  testWidgets('Evaluaciones de la supervisora carga sin desbordes', (tester) async {
    await _pump(tester, 'sofia@argos.demo', const EvaluationsPage());
    expect(find.text('Evaluar a alguien'), findsOneWidget);
  });
}
