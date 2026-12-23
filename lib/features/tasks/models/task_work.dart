/// El tiempo de una persona en una tarea (`work` de `GET /tasks/{id}`).
class TaskWork {
  const TaskWork({
    required this.userId,
    required this.name,
    this.areas = const [],
    this.seconds = 0,
    this.reworkSeconds = 0,
    this.runningSince,
  });

  factory TaskWork.fromJson(Map<String, dynamic> json) => TaskWork(
    userId: '${json['user_id']}',
    name: '${json['name'] ?? ''}',
    areas: [for (final a in (json['areas'] as List? ?? const [])) '$a'],
    seconds: (json['seconds'] as num?)?.toInt() ?? 0,
    reworkSeconds: (json['rework_seconds'] as num?)?.toInt() ?? 0,
    runningSince: json['running_since'] == null ? null : DateTime.parse('${json['running_since']}').toLocal(),
  );

  final String userId;
  final String name;

  /// Lo que tenía a cargo; vacío si trabajó en toda la tarea.
  final List<String> areas;

  /// Tramos ya terminados.
  final int seconds;

  /// De ese total, lo que tardó corrigiendo devoluciones.
  final int reworkSeconds;

  /// Está trabajando desde esta hora.
  final DateTime? runningSince;

  bool get running => runningSince != null;

  /// Total hasta [now], con el tramo que sigue corriendo.
  Duration total(DateTime now) {
    final since = runningSince;
    final open = since == null || now.isBefore(since) ? Duration.zero : now.difference(since);
    return Duration(seconds: seconds) + open;
  }
}

/// "25 min", "1 h 05 min".
String workLabel(Duration d) => d.inMinutes < 60
    ? '${d.inMinutes} min'
    : '${d.inHours} h ${(d.inMinutes % 60).toString().padLeft(2, '0')} min';
