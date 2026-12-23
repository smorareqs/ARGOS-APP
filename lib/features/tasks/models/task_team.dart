import 'package:argos_app/features/tasks/models/task_summary.dart';

/// Un subempleado de la tarea. El asignado es el encargado general.
class TaskHelper {
  const TaskHelper({required this.userId, required this.name, this.areas = const [], this.doneAt});

  factory TaskHelper.fromJson(Map<String, dynamic> json) => TaskHelper(
    userId: '${json['user_id']}',
    name: '${json['name'] ?? ''}',
    areas: [for (final a in (json['areas'] as List? ?? const [])) '$a'],
    doneAt: json['done_at'] == null ? null : DateTime.parse('${json['done_at']}').toLocal(),
  );

  final String userId;
  final String name;

  /// Lo que tiene a cargo. Si coincide con una sección del checklist, esos
  /// puntos son suyos.
  final List<String> areas;

  /// Cuándo terminó su parte.
  final DateTime? doneAt;

  bool covers(String section) => areas.any((a) => a.toLowerCase() == section.toLowerCase());

  TaskHelper copyWith({List<String>? areas}) =>
      TaskHelper(userId: userId, name: name, areas: areas ?? this.areas, doneAt: doneAt);

  Map<String, Object> toJson() => {'user_id': userId, 'areas': areas};
}

/// Qué foto pide un punto del checklist.
enum PhotoRule {
  none('Sin foto', 'Se marca sin tomar fotos'),
  single('Una foto', 'Pide una foto para poder marcarlo'),
  beforeAfter('Antes y después', 'Pide una foto antes de empezar y otra al terminar');

  const PhotoRule(this.label, this.help);

  final String label;
  final String help;

  static PhotoRule of({required bool photo, required bool beforeAfter}) => beforeAfter
      ? PhotoRule.beforeAfter
      : photo
      ? PhotoRule.single
      : PhotoRule.none;
}

/// Un punto del checklist mientras se arma (tarea, plantilla o checklist).
class DraftItem {
  const DraftItem({required this.section, required this.text, this.photo = PhotoRule.none});

  factory DraftItem.fromJson(Map<String, dynamic> json) => DraftItem(
    section: '${json['section']}',
    text: '${json['text']}',
    photo: PhotoRule.of(
      photo: json['requires_photo'] as bool? ?? false,
      beforeAfter: json['requires_before_after'] as bool? ?? false,
    ),
  );

  static List<DraftItem> listFrom(Object? json) => [
    for (final i in (json as List? ?? const []).whereType<Map>()) DraftItem.fromJson(Map<String, dynamic>.from(i)),
  ];

  final String section;
  final String text;
  final PhotoRule photo;

  DraftItem copyWith({String? section, String? text, PhotoRule? photo}) =>
      DraftItem(section: section ?? this.section, text: text ?? this.text, photo: photo ?? this.photo);

  Map<String, Object> toJson() => {
    'section': section,
    'text': text,
    'requires_photo': photo != PhotoRule.none,
    'requires_before_after': photo == PhotoRule.beforeAfter,
  };
}

/// Secciones en el orden en que aparecen.
List<String> sectionsOf(List<DraftItem> items) => {for (final i in items) i.section}.toList();

/// Plantilla de tarea (`GET /task-templates`).
class TaskTemplate {
  const TaskTemplate({
    required this.id,
    required this.name,
    required this.type,
    required this.start,
    required this.end,
    this.highPriority = false,
    this.notes,
    this.assigneeId,
    this.helpers = const [],
    this.items = const [],
    this.timesUsed = 0,
  });

  factory TaskTemplate.fromJson(Map<String, dynamic> json) => TaskTemplate(
    id: '${json['id']}',
    name: '${json['name']}',
    type: TaskType.parse(json['type'] as String?),
    start: '${json['start']}',
    end: '${json['end']}',
    highPriority: json['priority'] == 'high',
    notes: json['notes'] as String?,
    assigneeId: json['assignee_id'] as String?,
    helpers: [
      for (final h in (json['helpers'] as List? ?? const []).whereType<Map>())
        TaskHelper.fromJson(Map<String, dynamic>.from(h)),
    ],
    items: DraftItem.listFrom(json['items']),
    timesUsed: (json['times_used'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String name;
  final TaskType type;
  final String start;
  final String end;
  final bool highPriority;
  final String? notes;
  final String? assigneeId;

  /// Equipo sugerido (sin nombre: se busca entre los asignables).
  final List<TaskHelper> helpers;
  final List<DraftItem> items;
  final int timesUsed;

  int get photoItems => items.where((i) => i.photo != PhotoRule.none).length;
}

/// Checklist que copian las limpiezas de una propiedad
/// (`GET /checklist-templates`).
class ChecklistTemplate {
  const ChecklistTemplate({
    required this.id,
    required this.name,
    required this.items,
    this.isDefault = false,
    this.propertiesCount = 0,
  });

  factory ChecklistTemplate.fromJson(Map<String, dynamic> json) => ChecklistTemplate(
    id: '${json['id']}',
    name: '${json['name']}',
    isDefault: json['is_default'] as bool? ?? false,
    propertiesCount: (json['properties_count'] as num?)?.toInt() ?? 0,
    items: DraftItem.listFrom(json['items']),
  );

  final String id;
  final String name;
  final bool isDefault;
  final int propertiesCount;
  final List<DraftItem> items;
}
