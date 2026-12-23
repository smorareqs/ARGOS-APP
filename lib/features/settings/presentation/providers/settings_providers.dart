import 'package:argos_app/features/auth/models/session.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/models/company_config.dart';
import 'package:argos_app/features/settings/models/permission_catalog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final companyConfigProvider = FutureProvider.autoDispose<CompanyConfig>(
  (ref) => ref.watch(settingsRepositoryProvider).config(),
);

final companyRolesProvider = FutureProvider.autoDispose<List<CompanyRole>>(
  (ref) => ref.watch(settingsRepositoryProvider).roles(),
);

/// Se vuelve a leer si el administrador cambia el sonido de la empresa.
final mySoundProvider = FutureProvider.autoDispose<MySound>((ref) {
  ref.watch(sessionControllerProvider.select((s) => s is AuthSignedIn ? s.session.tenant.sound : ''));
  return ref.watch(settingsRepositoryProvider).mySound();
});

/// Permisos de quien tiene la sesión.
final myPermissionsProvider = Provider<Set<String>>((ref) {
  final auth = ref.watch(sessionControllerProvider);
  return auth is AuthSignedIn ? auth.session.permissions : const {};
});

/// Si la persona entra a Configuración: puede cambiar al menos una parte.
bool canOpenSettings(Session session) => settingPermissions.any(session.can);

/// Tras un cambio propio no hace falta esperar el aviso del servidor.
Future<void> refreshAfterSettings(WidgetRef ref) =>
    ref.read(sessionControllerProvider.notifier).refreshSession();
