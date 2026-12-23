import 'package:argos_app/app.dart';
import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/router/app_router.dart';
import 'package:argos_app/features/auth/data/mock/auth_mock_routes.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/hospitality/data/hospitality_repository.dart';
import 'package:argos_app/features/hospitality/models/hospitality.dart';
import 'package:argos_app/features/parking/models/parking.dart';
import 'package:argos_app/features/settings/data/people_repository.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/models/role_templates.dart';
import 'package:argos_app/features/settings/presentation/pages/people_page.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/harness.dart';

Future<void> _enter(ProviderContainer container, String email) async {
  await booted(container);
  final session = container.read(sessionControllerProvider.notifier);
  expect(await session.login(email, demoPassword), isNull);
  if (container.read(sessionControllerProvider) is AuthAwaitingTotp) {
    expect(await session.submitTotp(mockDemoTotp), isNull);
  }
  session.finishQuickUnlockOffer();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
  }
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// El rol "Parqueos" que crearía el administrador, y Ana con él.
Future<void> _giveParking(ProviderContainer admin) async {
  final template = roleTemplates.firstWhere((t) => t.name == 'Parqueos');
  final role = await admin
      .read(settingsRepositoryProvider)
      .createRole(name: 'Encargado de parqueos', permissions: template.permissions, scoped: template.scoped);
  final people = admin.read(peopleRepositoryProvider);
  final ana = (await people.members()).firstWhere((p) => p.fullName == 'Ana López');
  await people.changeRole(ana.id, role.key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('el administrador invita, reenvía, cancela, suspende y cambia de rol', () async {
    final container = Harness().container();
    await _enter(container, 'admin@argos.demo');
    final people = container.read(peopleRepositoryProvider);

    await people.invite(email: ' Pablo@Correo.gt ', roleKey: 'security', propertyIds: const {});
    final sent = (await people.invitations()).single;
    expect((sent.email, sent.roleName, sent.expired), ('pablo@correo.gt', 'Seguridad', false));
    await expectLater(
      people.invite(email: 'pablo@correo.gt', roleKey: 'security', propertyIds: const {}),
      throwsA(isA<ApiException>()),
    );
    await people.resend(sent.id);
    await people.cancel(sent.id);
    expect(await people.invitations(), isEmpty);

    final ana = (await people.members()).firstWhere((p) => p.fullName == 'Ana López');
    await people.setSuspended(ana.id, suspended: true);
    expect((await people.members()).firstWhere((p) => p.id == ana.id).suspended, isTrue);
    await people.setSuspended(ana.id, suspended: false);

    final me = (await people.members()).firstWhere((p) => p.roleKey == 'admin');
    await expectLater(people.changeRole(me.id, 'cleaner'), throwsA(isA<ApiException>()));
  });

  test('un espacio con salida y llegada el mismo día es de quien llega', () {
    ParkingSpot spot(String guest, String from, String to) => ParkingSpot.fromJson({
      'space_code': 'A-1',
      'building': 'Torre',
      'guest_name': guest,
      'from': from,
      'to': to,
    });
    const space = ParkingSpace(id: '1', code: 'A-1', building: 'Torre', level: '', kind: 'guest', blocked: false);
    ParkingRow on(int day) => parkingRows(
      [space],
      [spot('Nuevo', '2026-10-12', '2026-10-15'), spot('Viejo', '2026-10-10', '2026-10-12')],
      DateTime(2026, 10, day),
    ).single;
    expect(on(9).free, isTrue);
    expect(on(11).taken!.guestName, 'Viejo');
    expect(on(12).taken!.guestName, 'Nuevo');
    expect(on(16).free, isTrue);
  });

  testWidgets('el encargado de parqueos ve su pantalla y asigna un espacio', (tester) async {
    _tall(tester);
    // La pantalla muestra el día del teléfono: el servidor simulado, el mismo.
    final today = DateUtils.dateOnly(DateTime.now()).add(const Duration(hours: 9));
    final harness = Harness(now: today);
    final container = harness.container();
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ArgosApp()));
    await _settle(tester);
    await tester.runAsync(() async {
      final admin = harness.container();
      await _enter(admin, 'admin@argos.demo');
      await _giveParking(admin);
      await _enter(container, 'ana@argos.demo');
    });
    await _settle(tester);

    expect(find.text('Parqueos'), findsWidgets);
    expect(find.text('P123-456'), findsOneWidget);
    await tester.tap(find.text('E-10'));
    await _settle(tester);
    expect(find.text('Asignar E-10'), findsOneWidget);
    await tester.tap(find.byIcon(CustomIcons.add).first);
    await tester.enterText(find.widgetWithText(TextField, 'P123-456'), 'p555aaa');
    await tester.tap(find.widgetWithText(PrimaryButton, 'Asignar'));
    await _settle(tester);
    expect(find.text('P555AAA'), findsOneWidget);

    await tester.tap(find.text('P555AAA'));
    await _settle(tester);
    await tester.tap(find.text('Liberar espacio'));
    await _settle(tester);
    await tester.tap(find.text('Liberar'));
    await _settle(tester);
    expect(find.text('P555AAA'), findsNothing);
    final spots = await tester.runAsync(
      () => container.read(hospitalityRepositoryProvider).assignments(DateTime.now(), DateTime.now()),
    );
    expect(spots!.any((s) => s.plate == 'P555AAA'), isFalse);
  });

  testWidgets('Colaboradores invita desde la app y Más abre lo que no cabe en la barra', (tester) async {
    _tall(tester);
    final container = Harness().container();
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ArgosApp()));
    await _settle(tester);
    await tester.runAsync(() => _enter(container, 'admin@argos.demo'));
    await _settle(tester);

    // Pantallas que se abren desde Más: antes el guard regresaba a Hoy.
    final router = container.read(appRouterProvider);
    for (final route in ['/roster', '/hr/requests', '/evaluations', '/task-templates', '/checklists', '/section/parking']) {
      router.push(route);
      await _settle(tester);
      expect(router.routerDelegate.currentConfiguration.last.matchedLocation, route);
      router.pop();
      await _settle(tester);
    }

    router.push('/settings/people');
    await _settle(tester);
    expect(find.byType(PeoplePage), findsOneWidget);
    await tester.tap(find.text('Invitar a alguien'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).last, 'pablo@correo.gt');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Seguridad'));
    await tester.pump();
    await tester.tap(find.text('Enviar invitación'));
    await _settle(tester);
    expect(find.text('pablo@correo.gt'), findsOneWidget);
    expect(find.text('Seguridad · sin aceptar'), findsOneWidget);
  });
}
