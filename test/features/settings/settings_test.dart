import 'package:argos_app/app.dart';
import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/realtime/realtime_client.dart';
import 'package:argos_app/core/realtime/realtime_providers.dart';
import 'package:argos_app/core/router/app_router.dart';
import 'package:argos_app/core/sound/notice_sound.dart';
import 'package:argos_app/features/auth/data/mock/auth_mock_routes.dart';
import 'package:argos_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:argos_app/features/auth/models/session.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/auth/presentation/providers/session_sync.dart';
import 'package:argos_app/features/settings/data/mock/mock_default_roles.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/models/brand_presets.dart';
import 'package:argos_app/features/settings/models/permission_catalog.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/harness.dart';

const _admin = 'admin@argos.demo';
const _ana = 'ana@argos.demo';

Future<void> _enter(ProviderContainer container, String email) async {
  await booted(container);
  final session = container.read(sessionControllerProvider.notifier);
  expect(await session.login(email, demoPassword), isNull);
  if (container.read(sessionControllerProvider) is AuthAwaitingTotp) {
    expect(await session.submitTotp(mockDemoTotp), isNull);
  }
  session.finishQuickUnlockOffer();
}

Session _session(ProviderContainer c) => (c.read(sessionControllerProvider) as AuthSignedIn).session;

Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 60));

/// Un teléfono con la sesión de [email], atento a los cambios del
/// administrador.
Future<ProviderContainer> _phone(Harness harness, String email) async {
  final container = harness.container();
  await _enter(container, email);
  container.read(realtimeClientProvider).connect();
  container.listen(sessionSyncProvider, (_, _) {});
  return container;
}

Future<void> _settle(WidgetTester tester, {int frames = 30}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() => CustomColors.applyBrand(null));

  test('las combinaciones listas cumplen las reglas de color del servidor', () {
    for (final preset in brandPresets) {
      final palette = preset.palette;
      if (palette == null) continue;
      for (final part in BrandPart.values) {
        expect(part.problem(part.of(palette)), isNull, reason: '${preset.name}: ${part.label}');
      }
    }
    expect(BrandPart.action.problem(const Color(0xFFF2C94C)), isNotNull);
    expect(BrandPart.background.problem(const Color(0xFF12304E)), isNotNull);
  });

  test('todos los permisos tienen su texto en español', () {
    final labeled = {for (final m in permissionModules) ...m.labels.keys};
    final all = {for (final r in mockDefaultRoles) ...r.permissions};
    expect(labeled.difference(all), isEmpty);
    expect(all.difference(labeled), isEmpty);
  });

  test('lo que cambia el administrador llega a los demás teléfonos', () async {
    final harness = Harness();
    final admin = await _phone(harness, _admin);
    final ana = await _phone(harness, _ana);
    expect(_session(ana).can('settings.appearance'), isFalse);

    final repo = admin.read(settingsRepositoryProvider);
    final cleaner = (await repo.roles()).firstWhere((r) => r.key == 'cleaner');
    final saved = await repo.setPermissions(cleaner.id, {...cleaner.permissions, 'settings.appearance'});
    expect(saved.customized, isTrue);
    await _wait();
    expect(_session(ana).can('settings.appearance'), isTrue);

    // Ana ya puede cambiar los colores, pero nada más.
    final anaRepo = ana.read(settingsRepositoryProvider);
    await anaRepo.save({'brand': brandPresets[1].palette!.toJson()});
    await _wait();
    expect(_session(admin).tenant.brand, brandPresets[1].palette);
    await expectLater(anaRepo.save({'notification_sound': 'gota'}), throwsA(isA<ApiException>()));

    // La copia local los conserva para abrir sin conexión.
    final cached = await ana.read(authRepositoryProvider).cachedSession();
    expect(cached!.session.tenant.brand, brandPresets[1].palette);

    await repo.resetRole(cleaner.id);
    await _wait();
    expect(_session(ana).can('settings.appearance'), isFalse);
  });

  test('el rol Administrador no se toca y nadie da lo que no tiene', () async {
    final harness = Harness();
    final admin = await _phone(harness, _admin);
    final repo = admin.read(settingsRepositoryProvider);
    final roles = await repo.roles();
    final own = roles.firstWhere((r) => r.isAdmin);
    expect(own.editable, isFalse);
    await expectLater(repo.setPermissions(own.id, {'tasks.read'}), throwsA(isA<ApiException>()));
    expect(canGrant({'tasks.read'}, 'roles.manage'), isFalse);
    expect(canGrant({'tasks.read'}, 'hr.attendance.own'), isTrue);
  });

  test('sonido: el de la empresa, y el propio solo si se permite', () async {
    final harness = Harness();
    final admin = await _phone(harness, _admin);
    final ana = await _phone(harness, _ana);
    final company = admin.read(settingsRepositoryProvider);
    final mine = ana.read(settingsRepositoryProvider);

    await company.save({'notification_sound': 'campana'});
    await _wait();
    expect(ana.read(activeNoticeSoundProvider), NoticeSound.campana);
    await expectLater(mine.setMySound('gota'), throwsA(isA<ApiException>()));

    await company.save({'notification_sound_personal': true});
    await mine.setMySound('gota');
    await ana.read(sessionControllerProvider.notifier).refreshSession();
    expect(ana.read(activeNoticeSoundProvider), NoticeSound.gota);
    expect(_session(admin).tenant.sound, 'campana');
  });

  testWidgets('elegir colores los aplica al guardar y se van al cerrar sesión', (tester) async {
    tester.view.physicalSize = const Size(900, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final played = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('argos/sound'), (call) async {
      played.add(call.arguments);
      return null;
    });

    final container = Harness().container();
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ArgosApp()));
    await _settle(tester);
    await tester.runAsync(() => _enter(container, _admin));
    await _settle(tester);

    container.read(appRouterProvider).push('/settings');
    await _settle(tester);
    expect(find.text('Colores de la app'), findsOneWidget);
    expect(find.textContaining('Administrador', findRichText: true), findsWidgets);

    await tester.tap(find.text('Colores de la app'));
    await _settle(tester);
    await tester.tap(find.text('Entre Arenas'));
    await _settle(tester);
    expect(CustomColors.brand, isNull, reason: 'la vista previa no cambia la app');
    await tester.tap(find.text('Guardar'));
    await _settle(tester);

    final brand = brandPresets[1].palette!;
    expect(CustomColors.brand, brand);
    final title = tester.widget<Text>(find.text('Colores de la app').last);
    expect(title.style!.color, brand.primary);

    // Un aviso que llega con la app abierta suena con el sonido elegido.
    mockRealtimeBus.add(
      RealtimeMessage('notification', {
        'id': 'ntf-sonido',
        'type': 'task_late',
        'title': 'Tarea retrasada',
        'body': '',
        'data': <String, dynamic>{},
        'read_at': null,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    await _settle(tester);
    expect(played, ['argos']);

    await tester.runAsync(() => container.read(sessionControllerProvider.notifier).logout());
    await _settle(tester);
    expect(CustomColors.brand, isNull);
  });
}
