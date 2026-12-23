import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/router/app_router.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/hr/data/hr_repository.dart';
import 'package:argos_app/features/hr/data/staff_repository.dart';
import 'package:argos_app/features/hr/models/staff.dart';
import 'package:argos_app/features/hr/presentation/pages/attendance_page.dart';
import 'package:argos_app/features/hr/presentation/pages/schedules_pages.dart';
import 'package:argos_app/features/hr/presentation/pages/team_attendance_page.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/harness.dart';
import '../notifications/inbox_test.dart' show signedIn;

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pumpAndSettle();
}

Future<void> _pump(WidgetTester tester, ProviderContainer c, Widget app) async {
  tester.view.physicalSize = const Size(390, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(UncontrolledProviderScope(container: c, child: app));
  await _settle(tester);
}

Matcher _says(String text) => throwsA(isA<ApiException>().having((e) => e.detail, 'detail', contains(text)));

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('desayuno y almuerzo: uno de cada uno, con los minutos de más', () async {
    final harness = Harness();
    final repo = (await signedIn(harness, 'ana@argos.demo')).read(hrRepositoryProvider);
    await expectLater(repo.startBreak('breakfast'), _says('Marca tu entrada'));
    await repo.clock(entering: true, lat: 14.6, lng: -90.5);
    final r = await repo.startBreak('breakfast');
    expect(r.runningBreak!.allowedMinutes, 30);
    expect(r.runningBreak!.overAt(r.runningBreak!.startedAt.add(const Duration(minutes: 34))), 4);
    await expectLater(repo.startBreak('lunch'), _says('en curso'));
    // Menos de un minuto fue un toque por error.
    expect((await repo.endBreak()).breaks, isEmpty);
    await repo.startBreak('breakfast');
    harness.clock.advance(const Duration(minutes: 35));
    final done = (await repo.endBreak()).breaks.single;
    expect((done.minutes, done.overMinutes, done.running), (35, 5, false));
    await expectLater(repo.startBreak('breakfast'), _says('Ya marcaste'));
    await repo.startBreak('lunch');
    final out = await repo.clock(entering: false, lat: 14.6, lng: -90.5);
    expect(out.breaks.last.unfinished, isTrue);
  });

  testWidgets('se empieza y se termina desde el marcaje', (tester) async {
    final harness = Harness(now: DateTime.now());
    late ProviderContainer c;
    await tester.runAsync(() async {
      c = await signedIn(harness, 'ana@argos.demo');
      await c.read(hrRepositoryProvider).clock(entering: true, lat: 14.6, lng: -90.5);
    });
    await _pump(tester, c, const MaterialApp(home: AttendancePage()));
    expect(find.text('Empezar'), findsNWidgets(2));
    await tester.tap(find.text('Empezar').last);
    await _settle(tester);
    expect(find.text('Ya regresé'), findsOneWidget);
    expect(find.textContaining('Te quedan'), findsOneWidget);
    // Salir con la pausa en curso pregunta antes.
    await tester.tap(find.text('Marcar salida'));
    await _settle(tester);
    expect(find.text('No marcaste tu regreso'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await _settle(tester);
    await tester.tap(find.text('Ya regresé'));
    await _settle(tester);
    expect(find.text('Empezar'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('la supervisora ve los tiempos del equipo', (tester) async {
    late ProviderContainer c;
    await tester.runAsync(() async => c = await signedIn(Harness(now: DateTime.now()), 'sofia@argos.demo'));
    await _pump(tester, c, const MaterialApp(home: TeamAttendancePage()));
    expect(find.text('Marta Díaz'), findsOneWidget);
    expect(find.textContaining('7 min de más'), findsOneWidget);
    expect(find.text('1 comiendo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('resumen del horario', () {
    ScheduleBlock b(int d, [String s = '07:00']) => (weekday: d, startsAt: s, endsAt: '15:00');
    expect(scheduleSummary([]), 'Sin horario');
    expect(scheduleSummary([for (var d = 1; d <= 5; d++) b(d)]), 'Lun a Vie · 07:00 – 15:00');
    expect(scheduleSummary([b(1), b(3), b(0)]), 'Lun, Mié, Dom · 07:00 – 15:00');
    expect(scheduleSummary([b(1), b(2, '08:00')]), 'Lun, Mar · horas distintas por día');
  });

  testWidgets('el administrador cambia el horario de una persona', (tester) async {
    late ProviderContainer c;
    await tester.runAsync(() async {
      c = await signedIn(Harness(now: DateTime.now()), 'admin@argos.demo');
      final session = c.read(sessionControllerProvider.notifier);
      expect(await session.submitTotp('123456'), isNull);
      session.finishQuickUnlockOffer();
    });
    // Por el router: estas rutas tienen que estar permitidas.
    await _pump(tester, c, Consumer(builder: (_, ref, _) => MaterialApp.router(routerConfig: ref.watch(appRouterProvider))));
    final router = c.read(appRouterProvider);
    for (final path in ['/roster', '/hr/requests', '/evaluations', '/task-templates', '/checklists', '/attendance/team']) {
      router.go(path);
      await _settle(tester);
      expect(router.routerDelegate.currentConfiguration.uri.path, path);
    }
    router.go('/schedules');
    await _settle(tester);
    expect(find.text('Lun a Vie · 07:00 – 15:00'), findsNWidgets(2));
    await tester.tap(find.text('Luis Pérez'));
    await _settle(tester);
    expect(find.text('Descanso'), findsNWidgets(7));
    await tester.tap(find.byType(AppToggle).at(0));
    await tester.tap(find.byType(AppToggle).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar horario'));
    await _settle(tester);
    await _settle(tester); // La lista se vuelve a pedir después de guardar.
    expect(find.text('Lun, Mar · 07:00 – 15:00'), findsOneWidget);
    late List<StaffMember> staff;
    await tester.runAsync(() async => staff = await c.read(staffRepositoryProvider).staff());
    expect(staff.firstWhere((p) => p.id == 'emp-u-luis').schedule, hasLength(2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
