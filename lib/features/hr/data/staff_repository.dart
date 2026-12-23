import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/network/dio_client.dart';
import 'package:argos_app/core/realtime/realtime_providers.dart';
import 'package:argos_app/features/hr/models/staff.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fase 7: mis turnos, solicitudes y evaluaciones (fase07.md §4.3–§4.8).
class StaffRepository {
  StaffRepository(this._dio);

  final Dio _dio;

  // ── Turnos ───────────────────────────────────────────────

  Future<Roster> myRoster({String? from, String? to}) async => Roster.fromJson(
    _map(await _call(() => _dio.get<dynamic>('/roster/me', queryParameters: {'from': ?from, 'to': ?to}))),
  );

  // ── Solicitudes ──────────────────────────────────────────

  /// Personal activo con su horario semanal (users.manage o hr.schedules.manage).
  Future<List<StaffMember>> staff() async => [
    for (final it in _items(await _call(() => _dio.get<dynamic>('/employees'))))
      if (it['termination_date'] == null) StaffMember.fromJson(it),
  ];

  /// Reemplaza el horario semanal completo.
  Future<StaffMember> setSchedule(String id, List<ScheduleBlock> blocks) async => StaffMember.fromJson(
    _map(
      await _call(
        () => _dio.put<dynamic>(
          '/employees/$id/schedule',
          data: {
            'blocks': [
              for (final b in blocks) {'weekday': b.weekday, 'starts_at': b.startsAt, 'ends_at': b.endsAt},
            ],
          },
        ),
      ),
    ),
  );

  Future<List<EmployeeRequest>> requests({bool mine = true, String? status}) async => [
    for (final it in _items(await _call(() => _dio.get<dynamic>('/hr/requests', queryParameters: {if (mine) 'mine': true, 'status': ?status}))))
      EmployeeRequest.fromJson(it),
  ];

  Future<EmployeeRequest> request(String id) async => EmployeeRequest.fromJson(_map(await _call(() => _dio.get<dynamic>('/hr/requests/$id'))));

  Future<EmployeeRequest> createRequest(Map<String, dynamic> body) async =>
      EmployeeRequest.fromJson(_map(await _call(() => _dio.post<dynamic>('/hr/requests', data: body))));

  Future<EmployeeRequest> respond(String id, {required bool accept, String? note}) async => EmployeeRequest.fromJson(
    _map(await _call(() => _dio.post<dynamic>('/hr/requests/$id/peer', data: {'accept': accept, 'note': ?_clean(note)}))),
  );

  Future<EmployeeRequest> cancel(String id) async =>
      EmployeeRequest.fromJson(_map(await _call(() => _dio.post<dynamic>('/hr/requests/$id/cancel'))));

  Future<EmployeeRequest> approve(String id, {String? note}) async => EmployeeRequest.fromJson(
    _map(await _call(() => _dio.post<dynamic>('/hr/requests/$id/approve', data: {'note': ?_clean(note)}))),
  );

  Future<EmployeeRequest> reject(String id, String note) async =>
      EmployeeRequest.fromJson(_map(await _call(() => _dio.post<dynamic>('/hr/requests/$id/reject', data: {'note': note.trim()}))));

  Future<List<LeaveReason>> leaveReasons() async => [
    for (final it in _items(await _call(() => _dio.get<dynamic>('/hr/leave-reasons')))) LeaveReason.fromJson(it),
  ];

  Future<VacationBalance> vacationBalance() async =>
      VacationBalance.fromJson(_map(await _call(() => _dio.get<dynamic>('/hr/vacation-balance'))));

  Future<List<Coworker>> coworkers(String date) async => [
    for (final it in _items(await _call(() => _dio.get<dynamic>('/hr/coworkers', queryParameters: {'date': date})))) Coworker.fromJson(it),
  ];

  // ── Evaluaciones ─────────────────────────────────────────

  Future<List<Evaluation>> evaluations({bool mine = false}) async => [
    for (final it in _items(await _call(() => _dio.get<dynamic>('/evaluations', queryParameters: {if (mine) 'mine': true}))))
      Evaluation.fromJson(it),
  ];

  Future<Evaluation> evaluation(String id) async => Evaluation.fromJson(_map(await _call(() => _dio.get<dynamic>('/evaluations/$id'))));

  Future<Evaluation> acknowledgeEvaluation(String id, String? note) async => Evaluation.fromJson(
    _map(await _call(() => _dio.post<dynamic>('/evaluations/$id/acknowledge', data: {'note': ?_clean(note)}))),
  );

  Future<List<EvalPerson>> evaluationPeople() async => [
    for (final it in _items(await _call(() => _dio.get<dynamic>('/evaluations/people')))) EvalPerson.fromJson(it),
  ];

  Future<List<EvalTemplate>> evaluationTemplates() async => [
    for (final it in _items(await _call(() => _dio.get<dynamic>('/evaluation-templates')))) EvalTemplate.fromJson(it),
  ];

  Future<Evaluation> createEvaluation({
    required String templateId,
    required String employeeId,
    required String evaluatedOn,
    required List<EvalAnswer> answers,
  }) async => Evaluation.fromJson(
    _map(
      await _call(
        () => _dio.post<dynamic>(
          '/evaluations',
          data: {
            'template_id': templateId,
            'employee_id': employeeId,
            'evaluated_on': evaluatedOn,
            'answers': [for (final a in answers) a.toJson()],
          },
        ),
      ),
    ),
  );

  static String? _clean(String? s) => s == null || s.trim().isEmpty ? null : s.trim();

  static Map<String, dynamic> _map(Object? d) => d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};

  /// Listas: `{items: [...]}` o la lista sola.
  static List<Map<String, dynamic>> _items(Object? d) => [
    for (final it in d is Map ? (d['items'] is List ? d['items'] as List : const []) : (d is List ? d : const []))
      if (it is Map) Map<String, dynamic>.from(it),
  ];

  static Future<Object?> _call(Future<Response<dynamic>> Function() fn) async {
    try {
      return (await fn()).data;
    } on DioException catch (e) {
      final api = ApiException.fromDio(e);
      if (api != null) throw api;
      rethrow;
    }
  }
}

final staffRepositoryProvider = Provider<StaffRepository>((ref) => StaffRepository(ref.watch(dioClientProvider)));

/// Recarga cuando llega un aviso cuyo tipo cumple [match].
void _refreshOn(Ref ref, bool Function(String type) match) {
  ref.listen(realtimeMessagesProvider, (_, next) {
    final msg = next.valueOrNull;
    if (msg == null) return;
    final type = msg.data?['type'];
    final kind = msg.type == 'notification' && type is String ? type : msg.type;
    if (match(kind)) ref.invalidateSelf();
  });
}

final myRosterProvider = FutureProvider.autoDispose<Roster>((ref) {
  _refreshOn(ref, (t) => t.startsWith('roster') || t.startsWith('hr_request'));
  return ref.watch(staffRepositoryProvider).myRoster();
});

final staffListProvider = FutureProvider.autoDispose<List<StaffMember>>((ref) => ref.watch(staffRepositoryProvider).staff());

final myRequestsProvider = FutureProvider.autoDispose<List<EmployeeRequest>>((ref) {
  _refreshOn(ref, (t) => t.startsWith('hr_request'));
  return ref.watch(staffRepositoryProvider).requests();
});

/// Solicitudes de mi área por aprobar (ama de llaves, jefe de mantenimiento,
/// supervisión). Vacía si la sesión no aprueba.
final teamRequestsProvider = FutureProvider.autoDispose<List<EmployeeRequest>>((ref) async {
  _refreshOn(ref, (t) => t.startsWith('hr_request'));
  try {
    return await ref.watch(staffRepositoryProvider).requests(mine: false, status: 'pending');
  } on ApiException catch (e) {
    if (e.statusCode == 403 || e.statusCode == 404) return const [];
    rethrow;
  }
});

final requestDetailProvider = FutureProvider.autoDispose.family<EmployeeRequest, String>((ref, id) {
  _refreshOn(ref, (t) => t.startsWith('hr_request'));
  return ref.watch(staffRepositoryProvider).request(id);
});

final leaveReasonsProvider = FutureProvider.autoDispose<List<LeaveReason>>((ref) => ref.watch(staffRepositoryProvider).leaveReasons());

final vacationBalanceProvider = FutureProvider.autoDispose<VacationBalance>((ref) => ref.watch(staffRepositoryProvider).vacationBalance());

final coworkersProvider = FutureProvider.autoDispose.family<List<Coworker>, String>(
  (ref, date) => ref.watch(staffRepositoryProvider).coworkers(date),
);

final myEvaluationsProvider = FutureProvider.autoDispose<List<Evaluation>>((ref) {
  _refreshOn(ref, (t) => t.startsWith('evaluation'));
  return ref.watch(staffRepositoryProvider).evaluations(mine: true);
});

/// Las que hice o puedo ver de mi área (quien evalúa).
final teamEvaluationsProvider = FutureProvider.autoDispose<List<Evaluation>>((ref) {
  _refreshOn(ref, (t) => t.startsWith('evaluation'));
  return ref.watch(staffRepositoryProvider).evaluations();
});

final evaluationDetailProvider = FutureProvider.autoDispose.family<Evaluation, String>(
  (ref, id) => ref.watch(staffRepositoryProvider).evaluation(id),
);

final evaluationPeopleProvider = FutureProvider.autoDispose<List<EvalPerson>>((ref) => ref.watch(staffRepositoryProvider).evaluationPeople());

final evaluationTemplatesProvider = FutureProvider.autoDispose<List<EvalTemplate>>(
  (ref) => ref.watch(staffRepositoryProvider).evaluationTemplates(),
);
