import 'dart:async';

import 'package:argos_app/core/realtime/realtime_providers.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Vuelve a leer la sesión cuando el administrador cambia permisos, colores
/// o sonido (`session.changed`, fase08.md §4), y al reconectar, por si el
/// aviso se perdió.
final sessionSyncProvider = Provider<void>((ref) {
  var connections = 0;
  ref.listen(realtimeMessagesProvider, (_, next) {
    final type = next.valueOrNull?.type;
    // El primer `hello` llega con la sesión recién leída.
    final reconnected = type == 'hello' && ++connections > 1;
    if (type == 'session.changed' || reconnected) {
      unawaited(ref.read(sessionControllerProvider.notifier).refreshSession());
    }
  });
});

/// Colores con los que se pinta la app: los de la empresa con la sesión
/// abierta (o bloqueada con PIN) y los de ARGOS fuera de ella.
final activeBrandProvider = Provider<BrandPalette?>((ref) {
  return switch (ref.watch(sessionControllerProvider)) {
    AuthSignedIn(:final session) || AuthOfferingQuickUnlock(:final session) => session.tenant.brand,
    AuthLocked(:final cached) => cached?.tenant.brand,
    _ => null,
  };
});
