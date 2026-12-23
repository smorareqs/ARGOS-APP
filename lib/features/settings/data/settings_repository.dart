import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/network/dio_client.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/settings/models/company_config.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Configuración de la empresa y sus roles (fase08.md). El servidor revisa el
/// permiso de cada parte: aquí solo se muestra lo que se puede cambiar.
class SettingsRepository {
  SettingsRepository(this._dio, this._tenantId);

  final Dio _dio;
  final String _tenantId;

  String get _base => '/tenants/$_tenantId';

  Future<CompanyConfig> config() async =>
      CompanyConfig.fromJson(_map(await _call(() => _dio.get<dynamic>('$_base/settings'))));

  /// Solo los campos que cambian.
  Future<CompanyConfig> save(Map<String, Object?> changes) async =>
      CompanyConfig.fromJson(_map(await _call(() => _dio.patch<dynamic>('$_base/settings', data: changes))));

  Future<List<CompanyRole>> roles() async {
    final data = _map(await _call(() => _dio.get<dynamic>('$_base/roles')));
    return [
      for (final r in (data['items'] as List? ?? const []).whereType<Map>())
        CompanyRole.fromJson(Map<String, dynamic>.from(r)),
    ];
  }

  Future<CompanyRole> createRole({
    required String name,
    required Set<String> permissions,
    required bool scoped,
  }) async => CompanyRole.fromJson(
    _map(
      await _call(
        () => _dio.post<dynamic>(
          '$_base/roles',
          data: {'name': name, 'permissions': permissions.toList(), 'scoped': scoped},
        ),
      ),
    ),
  );

  Future<CompanyRole> setPermissions(String roleId, Set<String> permissions) async => CompanyRole.fromJson(
    _map(
      await _call(
        () => _dio.patch<dynamic>('$_base/roles/$roleId', data: {'permissions': permissions.toList()}),
      ),
    ),
  );

  /// Vuelve un rol del sistema a los permisos de ARGOS.
  Future<CompanyRole> resetRole(String roleId) async =>
      CompanyRole.fromJson(_map(await _call(() => _dio.post<dynamic>('$_base/roles/$roleId/reset'))));

  Future<void> deleteRole(String roleId) => _call(() => _dio.delete<dynamic>('$_base/roles/$roleId'));

  Future<MySound> mySound() async =>
      MySound.fromJson(_map(await _call(() => _dio.get<dynamic>('/notifications/sound'))));

  /// null = usar el de la empresa.
  Future<MySound> setMySound(String? key) async =>
      MySound.fromJson(_map(await _call(() => _dio.put<dynamic>('/notifications/sound', data: {'sound': key}))));

  static Map<String, dynamic> _map(dynamic data) =>
      data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

  Future<dynamic> _call(Future<Response<dynamic>> Function() request) async {
    try {
      return (await request()).data;
    } on DioException catch (e) {
      final api = ApiException.fromDio(e);
      if (api != null) throw api;
      rethrow;
    }
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final tenantId = ref.watch(
    sessionControllerProvider.select((s) => s is AuthSignedIn ? s.session.tenant.id : ''),
  );
  return SettingsRepository(ref.watch(dioClientProvider), tenantId);
});
