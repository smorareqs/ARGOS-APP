/// Fase 7 (fase07.md §4.3, §4.4, §4.7 y §4.8): mis turnos, solicitudes de
/// vacaciones, permisos y cambio de turno, y evaluaciones del personal.
library;

String _s(Object? v, [String def = '']) => v == null ? def : '$v';
String? _sn(Object? v) => v == null || '$v'.isEmpty ? null : '$v';
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
int? _in(Object? v) => v is num ? v.toInt() : (v == null ? null : int.tryParse('$v'));
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
bool _b(Object? v) => v == true;
DateTime? _t(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(Object? v) => [
  for (final it in v is List ? v : const [])
    if (it is Map) Map<String, dynamic>.from(it),
];
List<String> _ls(Object? v) => [for (final it in v is List ? v : const []) '$it'];

// ── Horario semanal de cada persona ──────────────────────

/// Un tramo del horario: 0 = domingo … 6 = sábado, horas `HH:MM`.
typedef ScheduleBlock = ({int weekday, String startsAt, String endsAt});

/// Ficha laboral, solo lo que pide armar su horario (`GET /employees`).
class StaffMember {
  const StaffMember({required this.id, required this.fullName, required this.position, required this.schedule, this.rotating = false});

  factory StaffMember.fromJson(Map<String, dynamic> j) => StaffMember(
    id: _s(j['id']),
    fullName: _s(j['full_name']),
    position: _s(j['position']),
    schedule: [
      for (final b in _l(j['schedule'])) (weekday: _i(b['weekday']), startsAt: _s(b['starts_at']), endsAt: _s(b['ends_at'])),
    ],
    rotating: j['rotation'] is Map,
  );

  final String id;
  final String fullName;
  final String position;
  final List<ScheduleBlock> schedule;

  /// Tiene turnos rotativos: mandan sobre el horario semanal.
  final bool rotating;
}

// ── Turnos ───────────────────────────────────────────────

class Shift {
  const Shift({
    required this.label,
    required this.code,
    required this.color,
    required this.startsAt,
    required this.endsAt,
    this.crossesMidnight = false,
  });

  factory Shift.fromJson(Map<String, dynamic> j) => Shift(
    label: _s(j['label']),
    code: _s(j['code']),
    color: _s(j['color'], 'sky'),
    startsAt: _s(j['starts_at']),
    endsAt: _s(j['ends_at']),
    crossesMidnight: _b(j['crosses_midnight']),
  );

  final String label;
  final String code;

  /// Nombre del color de la leyenda (`sage`, `sun`, `sky`…).
  final String color;
  final String startsAt;
  final String endsAt;
  final bool crossesMidnight;

  String get hours => '${_hhmm(startsAt)}–${_hhmm(endsAt)}${crossesMidnight ? ' (+1)' : ''}';
}

String _hhmm(String t) => t.length >= 5 ? t.substring(0, 5) : t;

class RosterDay {
  const RosterDay({required this.date, required this.kind, required this.source, this.shift, this.note, this.absence});

  factory RosterDay.fromJson(Map<String, dynamic> j) => RosterDay(
    date: _s(j['date']),
    shift: j['shift'] is Map ? Shift.fromJson(_m(j['shift'])) : null,
    kind: _s(j['kind'], j['shift'] is Map ? 'shift' : 'rest'),
    note: _sn(j['note']),
    source: _s(j['source'], 'weekly'),
    absence: j['absence'] is Map ? _s(_m(j['absence'])['type']) : null,
  );

  final String date;
  final Shift? shift;

  /// `shift`, `rest`, `leave` o `holiday`.
  final String kind;
  final String? note;

  /// `weekly`, `rotation`, `plan` o `swap`.
  final String source;

  /// Tipo de la ausencia aprobada ese día (`vacation`, `leave`) o null.
  final String? absence;

  String get label {
    if (absence == 'vacation') return 'Vacaciones';
    if (absence == 'leave') return 'Permiso';
    return switch (kind) {
      'leave' => 'Permiso',
      'holiday' => 'Asueto',
      'rest' => 'Descanso',
      _ => shift?.label ?? 'Sin turno',
    };
  }

  bool get works => absence == null && kind == 'shift' && shift != null;
}

class Roster {
  const Roster({required this.today, required this.days});

  factory Roster.fromJson(Map<String, dynamic> j) {
    final people = _l(j['people']);
    return Roster(
      today: _s(j['today']),
      days: [for (final d in people.isEmpty ? const <Map<String, dynamic>>[] : _l(people.first['days'])) RosterDay.fromJson(d)],
    );
  }

  final String today;
  final List<RosterDay> days;
}

// ── Solicitudes ──────────────────────────────────────────

const requestTypeLabels = {'vacation': 'Vacaciones', 'leave': 'Permiso', 'shift_swap': 'Cambio de turno'};

const requestStatusLabels = {
  'awaiting_peer': 'Espera a tu compañero',
  'pending': 'Por aprobar',
  'approved': 'Aprobada',
  'rejected': 'Rechazada',
  'cancelled': 'Cancelada',
};

class EmployeeRequest {
  const EmployeeRequest({
    required this.id,
    required this.number,
    required this.type,
    required this.status,
    required this.employeeName,
    required this.employeeUserId,
    required this.startsOn,
    required this.endsOn,
    required this.days,
    required this.createdAt,
    this.startTime,
    this.endTime,
    this.leaveReason,
    this.withPay,
    this.peerName,
    this.peerDate,
    this.note,
    this.decisionNote,
    this.decidedBy,
    this.decidedAt,
    this.fileUrl,
    this.canApprove = false,
    this.canReject = false,
    this.canCancel = false,
    this.canRespond = false,
  });

  factory EmployeeRequest.fromJson(Map<String, dynamic> j) {
    final emp = _m(j['employee']);
    final peer = j['peer'] is Map ? _m(j['peer']) : null;
    final can = _m(j['can']);
    return EmployeeRequest(
      id: _s(j['id']),
      number: _i(j['number']),
      type: _s(j['type']),
      status: _s(j['status']),
      employeeName: _s(emp['full_name']),
      employeeUserId: _s(emp['user_id']),
      startsOn: _s(j['starts_on']),
      endsOn: _s(j['ends_on'], _s(j['starts_on'])),
      startTime: _sn(j['start_time']),
      endTime: _sn(j['end_time']),
      days: _d(j['days']),
      leaveReason: _sn(j['leave_reason']),
      withPay: j['with_pay'] is bool ? j['with_pay'] as bool : null,
      peerName: peer == null ? null : _s(peer['full_name']),
      peerDate: _sn(j['peer_date']),
      note: _sn(j['note']),
      decisionNote: _sn(j['decision_note']),
      decidedBy: _sn(j['decided_by_name']),
      decidedAt: _t(j['decided_at']),
      fileUrl: _sn(j['file_url']),
      createdAt: _t(j['created_at']) ?? DateTime.now(),
      canApprove: _b(can['approve']),
      canReject: _b(can['reject']),
      canCancel: _b(can['cancel']),
      canRespond: _b(can['respond']),
    );
  }

  final String id;
  final int number;
  final String type;
  final String status;
  final String employeeName;
  final String employeeUserId;
  final String startsOn;
  final String endsOn;
  final String? startTime;
  final String? endTime;
  final double days;
  final String? leaveReason;
  final bool? withPay;
  final String? peerName;
  final String? peerDate;
  final String? note;
  final String? decisionNote;
  final String? decidedBy;
  final DateTime? decidedAt;
  final String? fileUrl;
  final DateTime createdAt;
  final bool canApprove;
  final bool canReject;
  final bool canCancel;
  final bool canRespond;

  String get typeLabel => requestTypeLabels[type] ?? 'Solicitud';
  String get statusLabel => requestStatusLabels[status] ?? status;
  bool get open => status == 'awaiting_peer' || status == 'pending';
}

class LeaveReason {
  const LeaveReason({required this.reason, required this.label, required this.withPay, this.days});

  factory LeaveReason.fromJson(Map<String, dynamic> j) =>
      LeaveReason(reason: _s(j['reason']), label: _s(j['label']), withPay: _b(j['with_pay']), days: j['days'] is num ? _d(j['days']) : null);

  final String reason;
  final String label;
  final bool withPay;
  final double? days;
}

class VacationBalance {
  const VacationBalance({required this.available, required this.taken, required this.pending, required this.perYear, required this.nextOn});

  factory VacationBalance.fromJson(Map<String, dynamic> j) => VacationBalance(
    available: _d(j['available']),
    taken: _d(j['taken']),
    pending: _d(j['pending']),
    perYear: _d(j['per_year']),
    nextOn: _s(j['next_on']),
  );

  final double available;
  final double taken;
  final double pending;
  final double perYear;
  final String nextOn;
}

class Coworker {
  const Coworker({required this.employeeId, required this.fullName, required this.position, this.shift});

  factory Coworker.fromJson(Map<String, dynamic> j) => Coworker(
    employeeId: _s(j['employee_id']),
    fullName: _s(j['full_name']),
    position: _s(j['position']),
    shift: j['shift'] is Map ? Shift.fromJson(_m(j['shift'])) : null,
  );

  final String employeeId;
  final String fullName;
  final String position;
  final Shift? shift;
}

String daysLabel(double d) {
  final n = d == d.roundToDouble() ? d.toInt().toString() : d.toStringAsFixed(1);
  return d == 1 ? '1 día' : '$n días';
}

// ── Evaluaciones ─────────────────────────────────────────

class ScaleLevel {
  const ScaleLevel({required this.points, required this.label});

  factory ScaleLevel.fromJson(Map<String, dynamic> j) => ScaleLevel(points: _i(j['points']), label: _s(j['label']));

  final int points;
  final String label;
}

class EvalItem {
  const EvalItem({
    required this.id,
    required this.type,
    required this.label,
    this.help = '',
    this.required = false,
    this.allowNote = false,
    this.rubric = const [],
    this.options = const [],
    this.min,
    this.max,
  });

  factory EvalItem.fromJson(Map<String, dynamic> j) => EvalItem(
    id: _s(j['id']),
    type: _s(j['type'], 'rating'),
    label: _s(j['label']),
    help: _s(j['help']),
    required: _b(j['required']),
    allowNote: _b(j['allow_note']),
    rubric: _ls(j['rubric']),
    options: _ls(j['options']),
    min: _in(j['min']),
    max: _in(j['max']),
  );

  final String id;

  /// `rating`, `choice`, `number` o `text`.
  final String type;
  final String label;
  final String help;
  final bool required;
  final bool allowNote;
  final List<String> rubric;
  final List<String> options;
  final int? min;
  final int? max;
}

class EvalSection {
  const EvalSection({required this.title, required this.items});

  factory EvalSection.fromJson(Map<String, dynamic> j) =>
      EvalSection(title: _s(j['title']), items: [for (final it in _l(j['items'])) EvalItem.fromJson(it)]);

  final String title;
  final List<EvalItem> items;
}

class ResultBand {
  const ResultBand({required this.minPercent, required this.label, required this.tone, this.detail = ''});

  factory ResultBand.fromJson(Map<String, dynamic> j) =>
      ResultBand(minPercent: _i(j['min_percent']), label: _s(j['label']), tone: _s(j['tone'], 'success'), detail: _s(j['detail']));

  final int minPercent;
  final String label;
  final String tone;
  final String detail;
}

class EvalDefinition {
  const EvalDefinition({
    required this.scale,
    required this.sections,
    this.bands = const [],
    this.instructions = '',
    this.shareWithEmployee = false,
    this.asksProperty = false,
  });

  factory EvalDefinition.fromJson(Map<String, dynamic> j) => EvalDefinition(
    instructions: _s(j['instructions']),
    shareWithEmployee: _b(j['share_with_employee']),
    asksProperty: _b(j['asks_property']),
    scale: [for (final s in _l(j['scale'])) ScaleLevel.fromJson(s)],
    sections: [for (final s in _l(j['sections'])) EvalSection.fromJson(s)],
    bands: [for (final b in _l(j['bands'])) ResultBand.fromJson(b)],
  );

  final String instructions;
  final bool shareWithEmployee;
  final bool asksProperty;
  final List<ScaleLevel> scale;
  final List<EvalSection> sections;
  final List<ResultBand> bands;

  Iterable<EvalItem> get items => sections.expand((s) => s.items);

  int get topPoints => scale.isEmpty ? 0 : scale.map((s) => s.points).reduce((a, b) => a > b ? a : b);

  /// Puntaje, máximo y nivel con las respuestas (igual que la API): un
  /// `rating` opcional sin calificar no cuenta en el máximo.
  ({int score, int max, int percent, ResultBand? band}) result(Map<String, EvalAnswer> answers) {
    var score = 0, max = 0;
    for (final it in items.where((i) => i.type == 'rating')) {
      final v = answers[it.id]?.value;
      if (v == null && !it.required) continue;
      max += topPoints;
      score += v ?? 0;
    }
    final percent = max == 0 ? 0 : (score * 100 / max).round();
    final sorted = [...bands]..sort((a, b) => b.minPercent.compareTo(a.minPercent));
    return (score: score, max: max, percent: percent, band: sorted.where((b) => percent >= b.minPercent).firstOrNull);
  }
}

class EvalAnswer {
  const EvalAnswer({required this.itemId, this.value, this.text, this.note});

  factory EvalAnswer.fromJson(Map<String, dynamic> j) =>
      EvalAnswer(itemId: _s(j['item_id']), value: _in(j['value']), text: _sn(j['text']), note: _sn(j['note']));

  final String itemId;
  final int? value;
  final String? text;
  final String? note;

  EvalAnswer copyWith({int? value, String? text, String? note}) =>
      EvalAnswer(itemId: itemId, value: value ?? this.value, text: text ?? this.text, note: note ?? this.note);

  Map<String, dynamic> toJson() => {
    'item_id': itemId,
    'value': ?value,
    if (text != null && text!.trim().isNotEmpty) 'text': text!.trim(),
    if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
  };
}

class Evaluation {
  const Evaluation({
    required this.id,
    required this.templateName,
    required this.employeeName,
    required this.evaluatedOn,
    required this.score,
    required this.maxScore,
    required this.percent,
    required this.shared,
    this.evaluatorName,
    this.propertyName,
    this.resultLabel,
    this.resultTone,
    this.acknowledgedAt,
    this.acknowledgementNote,
    this.canAcknowledge = false,
    this.definition,
    this.answers = const [],
  });

  factory Evaluation.fromJson(Map<String, dynamic> j) {
    final can = _m(j['can']);
    return Evaluation(
      id: _s(j['id']),
      templateName: _s(j['template_name'], 'Evaluación'),
      employeeName: _s(j['employee_name']),
      evaluatorName: _sn(j['evaluator_name']),
      propertyName: _sn(j['property_code']) == null ? _sn(j['property_name']) : '${j['property_code']} · ${_s(j['property_name'])}',
      evaluatedOn: _s(j['evaluated_on']),
      score: _i(j['score']),
      maxScore: _i(j['max_score']),
      percent: _i(j['percent']),
      resultLabel: _sn(j['result_label']),
      resultTone: _sn(j['result_tone']),
      shared: _b(j['shared']),
      acknowledgedAt: _t(j['acknowledged_at']),
      acknowledgementNote: _sn(j['acknowledgement_note']),
      canAcknowledge: _b(can['acknowledge']),
      definition: j['definition'] is Map ? EvalDefinition.fromJson(_m(j['definition'])) : null,
      answers: [for (final a in _l(j['answers'])) EvalAnswer.fromJson(a)],
    );
  }

  final String id;
  final String templateName;
  final String employeeName;
  final String? evaluatorName;
  final String? propertyName;
  final String evaluatedOn;
  final int score;
  final int maxScore;
  final int percent;
  final String? resultLabel;
  final String? resultTone;
  final bool shared;
  final DateTime? acknowledgedAt;
  final String? acknowledgementNote;
  final bool canAcknowledge;
  final EvalDefinition? definition;
  final List<EvalAnswer> answers;

  bool get pendingAck => canAcknowledge && acknowledgedAt == null;
}

class EvalTemplate {
  const EvalTemplate({required this.id, required this.name, required this.definition, this.description});

  factory EvalTemplate.fromJson(Map<String, dynamic> j) => EvalTemplate(
    id: _s(j['id']),
    name: _s(j['name']),
    description: _sn(j['description']),
    definition: EvalDefinition.fromJson(_m(j['definition'])),
  );

  final String id;
  final String name;
  final String? description;
  final EvalDefinition definition;
}

class EvalPerson {
  const EvalPerson({required this.employeeId, required this.fullName, required this.position, required this.area, this.lastEvaluated});

  factory EvalPerson.fromJson(Map<String, dynamic> j) => EvalPerson(
    employeeId: _s(j['employee_id']),
    fullName: _s(j['full_name']),
    position: _s(j['position']),
    area: _s(j['area']),
    lastEvaluated: _sn(j['last_evaluated']),
  );

  final String employeeId;
  final String fullName;
  final String position;
  final String area;
  final String? lastEvaluated;
}
