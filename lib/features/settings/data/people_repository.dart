import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/network/dio_client.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/settings/models/person.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Personas e invitaciones de la empresa (fase01.md §3.7).
class PeopleRepository {
  PeopleRepository(this._dio, this._tenantId);

  final Dio _dio;
  final String _tenantId;

  String get _base => '/tenants/$_tenantId';

  Future<List<Person>> members() async =>
      _items(await _call(() => _dio.get<dynamic>('$_base/members')), Person.fromJson);

  /// Las que faltan por aceptar y las que vencieron.
  Future<List<PendingInvitation>> invitations() async => [
    for (final j in _items(await _call(() => _dio.get<dynamic>('$_base/invitations')), (j) => j))
      if (j['status'] == 'pending' || j['status'] == 'expired') PendingInvitation.fromJson(j),
  ];

  /// [propertyIds] solo cuenta para los roles que ven sus propiedades.
  Future<void> invite({required String email, required String roleKey, required Set<String> propertyIds}) => _call(
    () => _dio.post<dynamic>(
      '$_base/invitations',
      data: {
        'email': email.trim().toLowerCase(),
        'role_key': roleKey,
        if (propertyIds.isNotEmpty) 'property_ids': propertyIds.toList(),
      },
    ),
  );

  Future<void> resend(String invitationId) =>
      _call(() => _dio.post<dynamic>('$_base/invitations/$invitationId/resend'));

  Future<void> cancel(String invitationId) => _call(() => _dio.delete<dynamic>('$_base/invitations/$invitationId'));

  Future<void> changeRole(String memberId, String roleKey) =>
      _call(() => _dio.patch<dynamic>('$_base/members/$memberId/role', data: {'role_key': roleKey}));

  Future<void> setSuspended(String memberId, {required bool suspended}) =>
      _call(() => _dio.post<dynamic>('$_base/members/$memberId/${suspended ? 'suspend' : 'reactivate'}'));

  static List<T> _items<T>(Object? data, T Function(Map<String, dynamic>) parse) => [
    for (final it in data is Map ? data['items'] as List? ?? const [] : const [])
      if (it is Map) parse(Map<String, dynamic>.from(it)),
  ];

  static Future<Object?> _call(Future<Response<dynamic>> Function() request) async {
    try {
      return (await request()).data;
    } on DioException catch (e) {
      final api = ApiException.fromDio(e);
      if (api != null) throw api;
      rethrow;
    }
  }
}

final peopleRepositoryProvider = Provider<PeopleRepository>((ref) {
  final tenantId = ref.watch(sessionControllerProvider.select((s) => s is AuthSignedIn ? s.session.tenant.id : ''));
  return PeopleRepository(ref.watch(dioClientProvider), tenantId);
});

typedef CompanyPeople = ({List<Person> members, List<PendingInvitation> invitations});

final companyPeopleProvider = FutureProvider.autoDispose<CompanyPeople>((ref) async {
  final repo = ref.watch(peopleRepositoryProvider);
  final (members, invitations) = await (repo.members(), repo.invitations()).wait;
  return (members: members, invitations: invitations);
});
