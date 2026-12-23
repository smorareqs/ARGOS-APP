import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/network/dio_client.dart';
import 'package:argos_app/core/realtime/realtime_providers.dart';
import 'package:argos_app/features/tasks/models/task_summary.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reserva de una limpieza de salida en la cola.
class QueueReservation {
  const QueueReservation({required this.code, required this.checkOutTime, this.id, this.guestName, this.checkedOutAt});

  factory QueueReservation.fromJson(Map<String, dynamic> j) => QueueReservation(
    id: j['id'] as String?,
    code: '${j['code'] ?? ''}',
    guestName: j['guest_name'] as String?,
    checkOutTime: '${j['check_out_time'] ?? ''}',
    checkedOutAt: DateTime.tryParse('${j['checked_out_at'] ?? ''}')?.toLocal(),
  );

  final String? id;
  final String code;
  final String? guestName;

  /// HH:MM prevista.
  final String checkOutTime;
  final DateTime? checkedOutAt;
}

/// Una tarea de la cola con su reserva y la siguiente llegada.
class QueueEntry {
  const QueueEntry({
    required this.task,
    this.readyAt,
    this.dueAt,
    this.reservation,
    this.nextArrivalCode,
    this.nextArrivalTime,
  });

  factory QueueEntry.fromJson(Map<String, dynamic> j) {
    final r = j['reservation'];
    final n = j['next_arrival'];
    return QueueEntry(
      task: TaskSummary.fromJson(j),
      readyAt: DateTime.tryParse('${j['ready_at'] ?? ''}')?.toLocal(),
      dueAt: DateTime.tryParse('${j['due_at'] ?? ''}')?.toLocal(),
      reservation: r is Map ? QueueReservation.fromJson(Map<String, dynamic>.from(r)) : null,
      nextArrivalCode: n is Map ? '${n['code'] ?? ''}' : null,
      nextArrivalTime: n is Map ? '${n['check_in_time'] ?? ''}' : null,
    );
  }

  final TaskSummary task;
  final DateTime? readyAt;
  final DateTime? dueAt;
  final QueueReservation? reservation;
  final String? nextArrivalCode;
  final String? nextArrivalTime;
}

/// `GET /tasks/queue` (fase07 §4.5).
class TaskQueue {
  const TaskQueue({
    required this.date,
    this.waiting = const [],
    this.ready = const [],
    this.inProgress = const [],
    this.done = const [],
  });

  factory TaskQueue.fromJson(Map<String, dynamic> j) {
    List<QueueEntry> list(String key) => [
      for (final it in (j[key] as List? ?? const []))
        if (it is Map) QueueEntry.fromJson(Map<String, dynamic>.from(it)),
    ];
    return TaskQueue(
      date: '${j['date'] ?? ''}',
      waiting: list('waiting'),
      ready: list('ready'),
      inProgress: list('in_progress'),
      done: list('done'),
    );
  }

  final String date;

  /// El huésped sigue en casa (por hora de salida) o falta marcarla lista.
  final List<QueueEntry> waiting;

  /// Listas para limpiar: primero la que salió primero.
  final List<QueueEntry> ready;
  final List<QueueEntry> inProgress;
  final List<QueueEntry> done;

  /// Listas que nadie ha tomado.
  int get free => ready.where((e) => e.task.assigneeId == null).length;
}

class TaskQueueRepository {
  TaskQueueRepository(this._dio);

  final Dio _dio;

  Future<TaskQueue> queue({String? date}) async =>
      TaskQueue.fromJson(_map(await _call(() => _dio.get<dynamic>('/tasks/queue', queryParameters: {'date': ?date}))));

  /// Asigna a quien llama la lista más antigua sin responsable. Devuelve el
  /// id de la tarea, o null si no hay ninguna.
  Future<String?> takeNext() async {
    try {
      return '${_map(await _call(() => _dio.post<dynamic>('/tasks/queue/next')))['id']}';
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> markReady(String taskId) => _call(() => _dio.post<dynamic>('/tasks/$taskId/ready'));

  static Map<String, dynamic> _map(Object? d) => d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};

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

final taskQueueRepositoryProvider = Provider<TaskQueueRepository>(
  (ref) => TaskQueueRepository(ref.watch(dioClientProvider)),
);

/// La cola de hoy. Se recarga con los avisos de tareas (lista, asignada, etc.).
final taskQueueProvider = FutureProvider.autoDispose<TaskQueue>((ref) {
  ref.listen(realtimeMessagesProvider, (_, next) {
    final msg = next.valueOrNull;
    if (msg == null) return;
    final type = msg.data?['type'];
    final kind = msg.type == 'notification' && type is String ? type : msg.type;
    if (kind.startsWith('task')) ref.invalidateSelf();
  });
  return ref.watch(taskQueueRepositoryProvider).queue();
});
