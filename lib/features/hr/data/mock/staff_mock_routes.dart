import 'dart:convert';

import 'package:argos_app/core/network/mock/mock_backend.dart';
import 'package:argos_app/features/hr/data/mock/evaluation_catalog.dart';
import 'package:argos_app/features/tasks/data/mock/tasks_mock_routes.dart';

/// Rutas simuladas de la fase 7: mis turnos (`/roster/me`), solicitudes
/// (`/hr/requests`) y evaluaciones (`/evaluations`). Los formatos son las
/// plantillas de ARGOS del backend. `ana@argos.demo` tiene una evaluación de
/// desempeño semanal por dar acuse; Marta le pide un cambio de turno.
void registerStaffMockRoutes(MockBackend backend, {DateTime Function()? clock}) {
  final api = _MockStaff(clock ?? DateTime.now);
  backend
    ..on('GET', '/employees', api.auth(api.employees))
    ..on('PUT', '/employees/{employee_id}/schedule', api.auth(api.setSchedule))
    ..on('GET', '/roster/me', api.auth(api.roster))
    ..on('GET', '/hr/leave-reasons', api.auth((req, who) => MockResponse.json({'items': _reasons})))
    ..on('GET', '/hr/vacation-balance', api.auth(api.balance))
    ..on('GET', '/hr/coworkers', api.auth(api.coworkers))
    ..on('GET', '/hr/requests', api.auth(api.listRequests))
    ..on('POST', '/hr/requests', api.auth(api.createRequest))
    ..on('GET', '/hr/requests/{request_id}', api.auth((req, who) => api.requestOut(req.pathParams['request_id']!, who)))
    ..on('POST', '/hr/requests/{request_id}/peer', api.auth((req, who) => api.decide(req, who, 'peer')))
    ..on('POST', '/hr/requests/{request_id}/approve', api.auth((req, who) => api.decide(req, who, 'approve')))
    ..on('POST', '/hr/requests/{request_id}/reject', api.auth((req, who) => api.decide(req, who, 'reject')))
    ..on('POST', '/hr/requests/{request_id}/cancel', api.auth((req, who) => api.decide(req, who, 'cancel')))
    ..on('GET', '/evaluations', api.auth(api.listEvaluations))
    ..on('POST', '/evaluations', api.auth(api.createEvaluation))
    ..on('GET', '/evaluations/people', api.auth(api.people))
    ..on('GET', '/evaluation-templates', api.auth(api.templates))
    ..on('GET', '/evaluations/{evaluation_id}', api.auth((req, who) => api.evaluationOut(req.pathParams['evaluation_id']!, who)))
    ..on('POST', '/evaluations/{evaluation_id}/acknowledge', api.auth(api.acknowledge));
}

typedef _Who = (String, String, String);

const _reasons = [
  {'reason': 'medical', 'label': 'Cita médica', 'with_pay': true, 'days': null},
  {'reason': 'igss', 'label': 'IGSS', 'with_pay': true, 'days': null},
  {'reason': 'bereavement', 'label': 'Fallecimiento de familiar', 'with_pay': true, 'days': 3},
  {'reason': 'marriage', 'label': 'Matrimonio', 'with_pay': true, 'days': 5},
  {'reason': 'birth', 'label': 'Nacimiento de un hijo', 'with_pay': true, 'days': 2},
  {'reason': 'court', 'label': 'Citación judicial', 'with_pay': true, 'days': null},
  {'reason': 'study', 'label': 'Estudios', 'with_pay': false, 'days': null},
  {'reason': 'personal', 'label': 'Asunto personal', 'with_pay': false, 'days': null},
  {'reason': 'other', 'label': 'Otro', 'with_pay': false, 'days': null},
];

const _team = [('u-ana', 'Ana López', 'Camarista'), ('u-marta', 'Marta Díaz', 'Camarista'), ('u-luis', 'Luis Pérez', 'Técnico')];

bool _approver(_Who who) => who.$3 == 'supervisor' || who.$3 == 'admin';

class _MockStaff {
  _MockStaff(this._now);

  final DateTime Function() _now;
  final _requests = <String, Map<String, dynamic>>{};
  final _evaluations = <String, Map<String, dynamic>>{};
  var _seq = 0;
  var _seeded = false;

  late final List<Map<String, dynamic>> _templates = [
    for (final (i, t) in (jsonDecode(mockEvaluationCatalog) as List).indexed)
      {...Map<String, dynamic>.from(t as Map), 'id': 'tpl-$i', 'catalog_key': t['key']},
  ];

  MockHandler auth(MockResponse Function(MockRequest, _Who) fn) => (req) {
    final who = mockWho(req, _now());
    if (who == null) return MockResponse.problem(401, 'La sesión venció.');
    _seed();
    return fn(req, who);
  };

  static String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  DateTime get _today {
    final n = _now();
    return DateTime(n.year, n.month, n.day);
  }

  final _schedules = <String, List<Object?>>{
    for (final (id, _, _) in _team)
      'emp-$id': [
        for (var d = 1; d <= 5; d++) {'weekday': d, 'starts_at': '07:00', 'ends_at': '15:00'},
      ],
    'emp-u-luis': [],
  };

  Map<String, dynamic> _employee((String, String, String) p) => {
    'id': 'emp-${p.$1}',
    'user_id': p.$1,
    'full_name': p.$2,
    'position': p.$3,
    'termination_date': null,
    'schedule': _schedules['emp-${p.$1}'],
    'rotation': null,
  };

  MockResponse employees(MockRequest req, _Who who) => who.$3 == 'admin'
      ? MockResponse.json({
          'items': [for (final p in _team) _employee(p)],
          'next_cursor': null,
        })
      : MockResponse.problem(403, 'No tienes permiso.');

  MockResponse setSchedule(MockRequest req, _Who who) {
    if (who.$3 != 'admin') return MockResponse.problem(403, 'No tienes permiso.');
    final id = req.pathParams['employee_id'];
    final person = _team.where((p) => 'emp-${p.$1}' == id).firstOrNull;
    if (person == null) return MockResponse.problem(404, 'El colaborador no existe.');
    final blocks = req.json['blocks'] as List;
    if (blocks.any((b) => '${(b as Map)['starts_at']}'.compareTo('${b['ends_at']}') >= 0)) {
      return MockResponse.problem(422, 'La hora de fin debe ser después de la de inicio.');
    }
    _schedules[id!] = blocks;
    return MockResponse.json(_employee(person));
  }

  void _seed() {
    if (_seeded) return;
    _seeded = true;
    final t = _today;
    // Marta le pide a Ana cambiar el turno del jueves que viene.
    final thu = t.add(Duration(days: ((DateTime.thursday - t.weekday) % 7) + 7));
    _requests['req-1'] = {
      'id': 'req-1', 'number': 1, 'type': 'shift_swap', 'status': 'awaiting_peer',
      'employee': {'id': 'emp-u-marta', 'user_id': 'u-marta', 'full_name': 'Marta Díaz', 'position': 'Camarista', 'area': 'housekeeping'},
      'starts_on': _day(thu), 'ends_on': _day(thu), 'days': 1,
      'peer': {'id': 'emp-u-ana', 'user_id': 'u-ana', 'full_name': 'Ana López'}, 'peer_date': _day(thu.add(const Duration(days: 1))),
      'note': 'Tengo cita en el IGSS el jueves.', 'created_at': _now().toUtc().toIso8601String(),
    };
    // Ana tiene una evaluación semanal por leer.
    final weekly = _templates.first;
    final def = Map<String, dynamic>.from(weekly['definition'] as Map);
    final answers = [
      for (final (i, item) in _items(def).indexed)
        if (item['type'] == 'rating') {'item_id': item['id'], 'value': i.isEven ? 4 : 3},
    ];
    _evaluations['ev-1'] = _evaluation('ev-1', weekly, def, 'u-ana', 'Ana López', _day(t.subtract(const Duration(days: 2))), answers, 'Sofía Méndez');
  }

  static List<Map<String, dynamic>> _items(Map<String, dynamic> def) => [
    for (final s in def['sections'] as List)
      for (final i in (s as Map)['items'] as List) Map<String, dynamic>.from(i as Map),
  ];

  Map<String, dynamic> _evaluation(
    String id,
    Map<String, dynamic> tpl,
    Map<String, dynamic> def,
    String userId,
    String name,
    String on,
    List<Map<String, dynamic>> answers,
    String evaluator,
  ) {
    final top = (def['scale'] as List).map((s) => (s as Map)['points'] as int).reduce((a, b) => a > b ? a : b);
    var score = 0, max = 0;
    for (final item in _items(def).where((i) => i['type'] == 'rating')) {
      final v = answers.where((a) => a['item_id'] == item['id']).firstOrNull?['value'] as int?;
      if (v == null && item['required'] != true) continue;
      max += top;
      score += v ?? 0;
    }
    final percent = max == 0 ? 0 : (score * 100 / max).round();
    final bands = [...(def['bands'] as List? ?? const [])]..sort((a, b) => (b['min_percent'] as int).compareTo(a['min_percent'] as int));
    final band = bands.where((b) => percent >= (b['min_percent'] as int)).firstOrNull;
    return {
      'id': id, 'template_id': tpl['id'], 'template_name': tpl['name'], 'employee_id': 'emp-$userId', 'user_id': userId,
      'employee_name': name, 'position': '', 'area': 'housekeeping', 'evaluator_name': evaluator, 'evaluated_on': on,
      'score': score, 'max_score': max, 'percent': percent, 'result_label': band?['label'], 'result_tone': band?['tone'],
      'shared': def['share_with_employee'] == true, 'acknowledged_at': null, 'acknowledgement_note': null,
      'created_at': _now().toUtc().toIso8601String(), 'definition': def, 'answers': answers,
    };
  }

  // ── Turnos ──

  Map<String, dynamic>? _shift(DateTime d) => d.weekday >= 6
      ? null
      : {'label': 'Día completo', 'code': 'DC', 'color': 'sage', 'starts_at': '07:00', 'ends_at': '15:00', 'crosses_midnight': false};

  MockResponse roster(MockRequest req, _Who who) {
    if (who.$3 == 'owner') return MockResponse.problem(404, 'No tienes ficha laboral.');
    final t = _today;
    final monday = t.subtract(Duration(days: t.weekday - 1));
    final days = <Map<String, dynamic>>[];
    for (var i = 0; i < 28; i++) {
      final d = monday.add(Duration(days: i));
      final approved = _requests.values.where(
        (r) => r['status'] == 'approved' && r['employee']['user_id'] == who.$1 && r['type'] != 'shift_swap' &&
            (r['starts_on'] as String).compareTo(_day(d)) <= 0 && (r['ends_on'] as String).compareTo(_day(d)) >= 0,
      ).firstOrNull;
      final shift = _shift(d);
      days.add({
        'date': _day(d),
        'shift': shift,
        'kind': i == 10 ? 'holiday' : (shift == null ? 'rest' : 'shift'),
        'note': i == 3 ? 'Repone 1 hora' : null,
        'source': i < 7 ? 'plan' : 'weekly',
        'absence': approved == null ? null : {'request_id': approved['id'], 'type': approved['type'], 'reason': approved['leave_reason']},
      });
    }
    return MockResponse.json({
      'from': _day(monday), 'to': _day(monday.add(const Duration(days: 27))), 'today': _day(t),
      'people': [
        {'employee_id': 'emp-${who.$1}', 'user_id': who.$1, 'full_name': who.$2, 'position': '', 'area': 'housekeeping', 'mode': 'weekly', 'can_plan': false, 'days': days},
      ],
    });
  }

  MockResponse balance(MockRequest req, _Who who) {
    final pending = _requests.values
        .where((r) => r['employee']['user_id'] == who.$1 && r['type'] == 'vacation' && r['status'] == 'pending')
        .fold<num>(0, (a, r) => a + (r['days'] as num));
    final taken = 4 + _requests.values
        .where((r) => r['employee']['user_id'] == who.$1 && r['type'] == 'vacation' && r['status'] == 'approved')
        .fold<num>(0, (a, r) => a + (r['days'] as num));
    return MockResponse.json({
      'employee_id': 'emp-${who.$1}', 'hire_date': '2024-03-01', 'years': 2, 'per_year': 15, 'earned': 15,
      'taken': taken, 'pending': pending, 'available': 15 - taken - pending, 'next_on': '2027-03-01',
    });
  }

  MockResponse coworkers(MockRequest req, _Who who) {
    final d = DateTime.tryParse(req.query['date'] ?? '') ?? _today;
    return MockResponse.json({
      'items': [
        for (final (id, name, pos) in _team)
          if (id != who.$1) {'employee_id': 'emp-$id', 'full_name': name, 'position': pos, 'shift': _shift(d)},
      ],
    });
  }

  // ── Solicitudes ──

  Map<String, dynamic> _withCan(Map<String, dynamic> r, _Who who) {
    final mine = r['employee']['user_id'] == who.$1;
    final peer = (r['peer'] as Map?)?['user_id'] == who.$1;
    final open = r['status'] == 'pending' || r['status'] == 'awaiting_peer';
    return {
      ...r,
      'can': {
        'approve': !mine && _approver(who) && r['status'] == 'pending',
        'reject': !mine && _approver(who) && r['status'] == 'pending',
        'cancel': mine && open,
        'respond': peer && r['status'] == 'awaiting_peer',
      },
    };
  }

  MockResponse listRequests(MockRequest req, _Who who) {
    final mine = req.query['mine'] == 'true';
    final status = req.query['status'];
    final items = _requests.values.where((r) {
      final involved = r['employee']['user_id'] == who.$1 || (r['peer'] as Map?)?['user_id'] == who.$1;
      if (mine && !involved) return false;
      if (!mine && !involved && !_approver(who)) return false;
      return status == null || r['status'] == status;
    }).toList()
      ..sort((a, b) => (b['number'] as int).compareTo(a['number'] as int));
    return MockResponse.json({'items': [for (final r in items) _withCan(r, who)], 'next_cursor': null});
  }

  MockResponse requestOut(String id, _Who who) {
    final r = _requests[id];
    return r == null ? MockResponse.problem(404, 'La solicitud no existe.') : MockResponse.json(_withCan(r, who));
  }

  MockResponse createRequest(MockRequest req, _Who who) {
    final b = req.json;
    final type = '${b['type']}';
    final from = DateTime.tryParse('${b['starts_on']}');
    if (from == null || from.isBefore(_today)) return MockResponse.problem(422, 'Elige un día de hoy en adelante.');
    final to = DateTime.tryParse('${b['ends_on'] ?? b['starts_on']}') ?? from;
    var days = 0.0;
    for (var d = from; !d.isAfter(to); d = d.add(const Duration(days: 1))) {
      if (_shift(d) != null) days++;
    }
    if (b['start_time'] != null) days = 0.5;
    if (type == 'vacation') {
      final available = (balance(req, who).body as Map)['available'] as num;
      if (days > available) return MockResponse.problem(422, 'Solo te quedan ${available.toInt()} días.');
    }
    Map<String, dynamic>? peer;
    if (type == 'shift_swap') {
      final p = _team.where((t) => 'emp-${t.$1}' == b['peer_employee_id']).firstOrNull;
      if (p == null) return MockResponse.problem(422, 'Elige a un compañero.');
      peer = {'id': 'emp-${p.$1}', 'user_id': p.$1, 'full_name': p.$2};
      days = 1;
    }
    final n = 2 + _seq++;
    final id = 'req-$n';
    _requests[id] = {
      'id': id, 'number': n, 'type': type, 'status': type == 'shift_swap' ? 'awaiting_peer' : 'pending',
      'employee': {'id': 'emp-${who.$1}', 'user_id': who.$1, 'full_name': who.$2, 'position': '', 'area': 'housekeeping'},
      'starts_on': _day(from), 'ends_on': type == 'shift_swap' ? _day(from) : _day(to),
      'start_time': b['start_time'], 'end_time': b['end_time'], 'days': days, 'leave_reason': b['leave_reason'],
      'with_pay': type == 'leave' ? (_reasons.where((r) => r['reason'] == b['leave_reason']).firstOrNull?['with_pay']) : null,
      'peer': peer, 'peer_date': b['peer_date'], 'note': b['note'], 'created_at': _now().toUtc().toIso8601String(),
    };
    return MockResponse.json(_withCan(_requests[id]!, who), status: 201);
  }

  MockResponse decide(MockRequest req, _Who who, String action) {
    final id = req.pathParams['request_id']!;
    final r = _requests[id];
    if (r == null) return MockResponse.problem(404, 'La solicitud no existe.');
    final can = _withCan(r, who)['can'] as Map;
    final note = (req.json['note'] as String?)?.trim();
    switch (action) {
      case 'peer':
        if (can['respond'] != true) return MockResponse.problem(409, 'Ya no espera tu respuesta.');
        r['status'] = req.json['accept'] == true ? 'pending' : 'rejected';
        r['peer_responded_at'] = _now().toUtc().toIso8601String();
      case 'approve' || 'reject':
        if (can[action] != true) return MockResponse.problem(403, 'No puedes responder esta solicitud.');
        if (action == 'reject' && (note == null || note.isEmpty)) {
          return MockResponse.problem(422, 'Escribe el motivo.');
        }
        r
          ..['status'] = action == 'approve' ? 'approved' : 'rejected'
          ..['decision_note'] = note
          ..['decided_by_name'] = who.$2
          ..['decided_at'] = _now().toUtc().toIso8601String();
      default:
        if (can['cancel'] != true) return MockResponse.problem(409, 'Ya no se puede cancelar.');
        r['status'] = 'cancelled';
    }
    return MockResponse.json(_withCan(r, who));
  }

  // ── Evaluaciones ──

  bool _evaluator(_Who who) => who.$3 == 'supervisor' || who.$3 == 'admin';

  Map<String, dynamic> _evalOut(Map<String, dynamic> e, _Who who, {bool full = false}) {
    final out = {...e};
    if (!full) {
      out
        ..remove('definition')
        ..remove('answers');
    }
    out['can'] = {'edit': _evaluator(who) && e['acknowledged_at'] == null, 'acknowledge': e['user_id'] == who.$1 && e['acknowledged_at'] == null && e['shared'] == true};
    return out;
  }

  MockResponse listEvaluations(MockRequest req, _Who who) {
    final mine = req.query['mine'] == 'true' || !_evaluator(who);
    final items = _evaluations.values.where((e) => mine ? e['user_id'] == who.$1 && e['shared'] == true : true).toList()
      ..sort((a, b) => (b['evaluated_on'] as String).compareTo(a['evaluated_on'] as String));
    return MockResponse.json({'items': [for (final e in items) _evalOut(e, who)], 'next_cursor': null});
  }

  MockResponse evaluationOut(String id, _Who who) {
    final e = _evaluations[id];
    if (e == null || (!_evaluator(who) && (e['user_id'] != who.$1 || e['shared'] != true))) {
      return MockResponse.problem(404, 'La evaluación no existe.');
    }
    return MockResponse.json(_evalOut(e, who, full: true));
  }

  MockResponse acknowledge(MockRequest req, _Who who) {
    final e = _evaluations[req.pathParams['evaluation_id']!];
    if (e == null || e['user_id'] != who.$1) return MockResponse.problem(404, 'La evaluación no existe.');
    if (e['acknowledged_at'] != null) return MockResponse.problem(409, 'Ya diste tu acuse.');
    e
      ..['acknowledged_at'] = _now().toUtc().toIso8601String()
      ..['acknowledgement_note'] = (req.json['note'] as String?)?.trim();
    return MockResponse.json(_evalOut(e, who, full: true));
  }

  MockResponse people(MockRequest req, _Who who) {
    if (!_evaluator(who)) return MockResponse.problem(403, 'No tienes permiso.');
    return MockResponse.json({
      'items': [
        for (final (id, name, pos) in _team)
          {
            'employee_id': 'emp-$id', 'user_id': id, 'full_name': name, 'position': pos,
            'area': id == 'u-luis' ? 'maintenance' : 'housekeeping',
            'last_evaluated': _evaluations.values.where((e) => e['user_id'] == id).map((e) => e['evaluated_on'] as String).fold<String?>(
              null, (a, b) => a == null || b.compareTo(a) > 0 ? b : a,
            ),
          },
      ],
    });
  }

  MockResponse templates(MockRequest req, _Who who) {
    if (!_evaluator(who)) return MockResponse.problem(403, 'No tienes permiso.');
    return MockResponse.json({'items': _templates});
  }

  MockResponse createEvaluation(MockRequest req, _Who who) {
    if (!_evaluator(who)) return MockResponse.problem(403, 'No tienes permiso.');
    final b = req.json;
    final tpl = _templates.where((t) => t['id'] == b['template_id']).firstOrNull;
    final person = _team.where((t) => 'emp-${t.$1}' == b['employee_id']).firstOrNull;
    if (tpl == null || person == null) return MockResponse.problem(404, 'El formato o la persona no existen.');
    final def = Map<String, dynamic>.from(tpl['definition'] as Map);
    final answers = [for (final a in b['answers'] as List? ?? const []) Map<String, dynamic>.from(a as Map)];
    for (final item in _items(def)) {
      if (item['required'] == true && item['type'] != 'text' && !answers.any((a) => a['item_id'] == item['id'] && a['value'] != null)) {
        return MockResponse.problem(422, 'Falta calificar: ${item['label']}');
      }
    }
    final id = 'ev-${2 + _seq++}';
    _evaluations[id] = _evaluation(id, tpl, def, person.$1, person.$2, '${b['evaluated_on']}', answers, who.$2);
    return MockResponse.json(_evalOut(_evaluations[id]!, who, full: true), status: 201);
  }
}
