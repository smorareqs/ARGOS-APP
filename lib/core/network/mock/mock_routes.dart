import 'dart:async';

import 'package:argos_app/core/network/connectivity_service.dart';
import 'package:argos_app/core/network/mock/mock_backend.dart';
import 'package:argos_app/features/auth/data/mock/auth_mock_routes.dart';
import 'package:argos_app/features/chat/data/mock/chat_mock_routes.dart';
import 'package:argos_app/features/hospitality/data/mock/hospitality_mock_routes.dart';
import 'package:argos_app/features/hr/data/mock/hr_mock_routes.dart';
import 'package:argos_app/features/hr/data/mock/staff_mock_routes.dart';
import 'package:argos_app/features/notifications/data/mock/notifications_mock_routes.dart';
import 'package:argos_app/features/settings/data/mock/settings_mock_routes.dart';
import 'package:argos_app/features/tasks/data/mock/tasks_mock_routes.dart';
import 'package:argos_app/features/tickets/data/mock/tickets_mock_routes.dart';
import 'package:argos_app/features/uploads/data/mock/files_mock_routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'mock_routes.g.dart';

/// Backend simulado con las rutas de todas las features.
///
/// Archivo compartido: cada feature agrega una sola línea `register...`
/// (ver reparto.md §2); nunca se reordena.
@Riverpod(keepAlive: true)
MockBackend mockBackend(Ref ref) {
  final backend = MockBackend();
  registerAuthMockRoutes(backend);
  registerFilesMockRoutes(backend);
  registerTasksMockRoutes(backend);
  registerNotificationsMockRoutes(backend);
  registerTicketsMockRoutes(backend);
  registerHospitalityMockRoutes(backend);
  registerHrMockRoutes(backend);
  registerChatMockRoutes(backend);
  registerStaffMockRoutes(backend);
  registerSettingsMockRoutes(backend);

  // El backend simulado vive en memoria: sin esto respondería aunque el
  // teléfono esté en modo avión. Así se prueban los estados sin conexión.
  final connectivity = ref.watch(connectivityServiceProvider);
  unawaited(connectivity.hasConnection().then((up) => backend.offline = !up));
  final sub = connectivity.watch().listen((up) => backend.offline = !up);
  ref.onDispose(sub.cancel);
  return backend;
}
