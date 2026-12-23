import 'dart:math';

import 'package:argos_app/core/network/mock/mock_backend.dart';
import 'package:argos_app/features/notifications/data/mock/notifications_mock_routes.dart' show mockNotify;
import 'package:argos_app/features/tasks/data/mock/tasks_mock_routes.dart';

/// Rutas simuladas de la fase 5: marcaje (`/attendance/*`), mis boletas
/// (`/payroll/me`), disciplina (`/disciplinary/me`) y métricas
/// (`/metrics/me`, `/metrics/team`, `/metrics/report`).
///
/// Cada persona de prueba tiene marcajes de lunes a viernes del mes pasado y
/// de este (hasta ayer); hoy no ha marcado. `ana@argos.demo` tiene una
/// llamada de atención por confirmar.
void registerHrMockRoutes(MockBackend backend, {DateTime Function()? clock}) {
  final api = _MockHr(clock ?? DateTime.now);
  backend
    ..on('GET', '/attendance/me', api.auth(api.myAttendance))
    ..on('POST', '/attendance/clock-in', api.auth((req, who) => api.clock(req, who, entering: true)))
    ..on('POST', '/attendance/clock-out', api.auth((req, who) => api.clock(req, who, entering: false)))
    ..on('POST', '/attendance/breaks/start', api.auth(api.startBreak))
    ..on('POST', '/attendance/breaks/end', api.auth(api.endBreak))
    ..on('GET', '/attendance/day', api.auth(api.day))
    ..on('GET', '/attendance/justifications', api.auth(api.justifications))
    ..on('POST', '/attendance/justifications/{id}/decide', api.auth(api.decideJustification))
    ..on('PUT', '/attendance/{record_id}/justification', api.auth(api.justify))
    ..on('GET', '/payroll/me', api.auth(api.payslips))
    ..on('GET', '/disciplinary/me', api.auth(api.disciplinary))
    ..on('POST', '/disciplinary/{action_id}/acknowledge', api.auth(api.acknowledge))
    ..on('GET', '/metrics/me', api.auth(api.myMetrics))
    ..on('GET', '/metrics/team', api.auth(api.team))
    ..on('GET', '/metrics/report', api.auth(api.report));
}

typedef _Who = (String, String, String);

class _Punch {
  _Punch(this.id, this.userId, this.name, this.clockIn, {this.clockOut, this.lat, this.lng});

  final String id;
  final String userId;
  final String name;
  DateTime clockIn;
  DateTime? clockOut;
  double? lat;
  double? lng;
  String? inPhoto;
  String? outPhoto;
  Map<String, dynamic>? justification;
  final breaks = <_Break>[];

  int? get minutes => clockOut?.difference(clockIn).inMinutes;
}

class _Break {
  _Break(this.kind, this.start, {this.end});

  final String kind;
  final DateTime start;
  DateTime? end;
  bool unfinished = false;

  Map<String, dynamic> toJson() {
    final minutes = unfinished ? null : end?.difference(start).inMinutes;
    return {
      'id': 'brk-${start.microsecondsSinceEpoch}',
      'kind': kind,
      'started_at': start.toUtc().toIso8601String(),
      'ended_at': end?.toUtc().toIso8601String(),
      'allowed_minutes': 30,
      'minutes': minutes,
      'over_minutes': minutes == null ? 0 : max(0, minutes - 30),
      'unfinished': unfinished,
    };
  }
}

class _MockHr {
  _MockHr(this._now);

  final DateTime Function() _now;
  final _punches = <String, List<_Punch>>{};
  final _acks = <String, (DateTime, String?)>{};
  var _seq = 0;

  MockHandler auth(MockResponse Function(MockRequest, _Who) fn) => (req) {
    final who = mockWho(req, _now());
    if (who == null) return MockResponse.problem(401, 'La sesión venció.');
    return fn(req, who);
  };

  static String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Marcajes de lunes a viernes desde el mes pasado hasta ayer (con alguna
  /// llegada tarde y alguna ausencia, siempre iguales para la misma persona).
  List<_Punch> _of(_Who who) => _punches.putIfAbsent(who.$1, () {
    final now = _now();
    final rnd = Random(who.$1.hashCode);
    final out = <_Punch>[];
    for (
      var d = DateTime(now.year, now.month - 1, 1);
      d.isBefore(DateTime(now.year, now.month, now.day));
      d = d.add(const Duration(days: 1))
    ) {
      if (d.weekday > 5 || rnd.nextInt(18) == 0) continue;
      final lateBy = rnd.nextInt(10) == 0 ? 14 + rnd.nextInt(20) : rnd.nextInt(9) - 4;
      final cin = DateTime(d.year, d.month, d.day, 7).add(Duration(minutes: lateBy));
      final cout = DateTime(d.year, d.month, d.day, 15).add(Duration(minutes: rnd.nextInt(25) - 5));
      final p = _Punch('att-${who.$1}-${_seq++}', who.$1, who.$2, cin, clockOut: cout, lat: 14.5986, lng: -90.5094);
      for (final (kind, hour) in const [('breakfast', 9), ('lunch', 12)]) {
        final start = DateTime(d.year, d.month, d.day, hour, d.day % 7);
        p.breaks.add(_Break(kind, start, end: start.add(Duration(minutes: (d.day + hour) % 11 == 0 ? 38 : 25 + d.day % 6))));
      }
      out.add(p);
    }
    return out;
  });

  static DateTime _start(_Punch p) => DateTime(p.clockIn.year, p.clockIn.month, p.clockIn.day, 7);
  static int _minutesLate(_Punch p) => p.clockIn.difference(_start(p)).inMinutes;
  static bool _late(_Punch p) => _minutesLate(p) > 10;

  Map<String, dynamic> _json(_Punch p) => {
    'id': p.id,
    'employee_id': 'emp-${p.userId}',
    'user_id': p.userId,
    'employee_name': p.name,
    'date': _day(p.clockIn),
    'clock_in_at': p.clockIn.toUtc().toIso8601String(),
    'clock_out_at': p.clockOut?.toUtc().toIso8601String(),
    'in_lat': p.lat,
    'in_lng': p.lng,
    'in_photo_file_id': p.inPhoto,
    'out_photo_file_id': p.outPhoto,
    'source': 'app',
    'autoclosed': false,
    'edit_reason': null,
    'worked_minutes': p.minutes,
    'late': _late(p),
    'scheduled_start_at': _start(p).toUtc().toIso8601String(),
    'minutes_late': _late(p) ? _minutesLate(p) : null,
    'justification': p.justification,
    'can_justify':
        _late(p) &&
        _now().difference(p.clockIn) <= const Duration(days: 7) &&
        (p.justification == null || p.justification!['status'] == 'pending'),
    'off_schedule': false,
    'breaks': [for (final b in p.breaks) b.toJson()],
  };

  bool _employee(_Who who) => who.$3 != 'owner';

  MockResponse myAttendance(MockRequest req, _Who who) {
    if (!_employee(who)) return MockResponse.problem(422, 'Tu usuario no tiene ficha de colaborador.');
    final now = _now();
    final month = req.query['month'] ?? '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final list = _of(who);
    final items = [
      for (final p in list.reversed)
        if (_day(p.clockIn).startsWith(month)) p,
    ];
    final open = list.where((p) => p.clockOut == null).firstOrNull;
    final days = {for (final p in items) _day(p.clockIn)};
    return MockResponse.json({
      'employee_id': 'emp-${who.$1}',
      'month': month,
      'open': open == null ? null : _json(open),
      'items': [for (final p in items) _json(p)],
      'worked_minutes': items.fold<int>(0, (a, p) => a + (p.minutes ?? 0)),
      'days_worked': days.length,
      'late_count': items.where((p) => _late(p) && p.justification?['status'] != 'accepted').length,
      'excused_count': items.where((p) => _late(p) && p.justification?['status'] == 'accepted').length,
      'late_grace_minutes': 10,
      'break_minutes': {'breakfast': 30, 'lunch': 30},
      'breaks_over_count': items.expand((p) => p.breaks).where((b) => (b.toJson()['over_minutes'] as int) > 0).length,
      'schedule': [
        for (var w = 1; w <= 5; w++) {'weekday': w, 'starts_at': '07:00', 'ends_at': '15:00'},
      ],
    });
  }

  MockResponse clock(MockRequest req, _Who who, {required bool entering}) {
    if (!_employee(who)) return MockResponse.problem(422, 'Tu usuario no tiene ficha de colaborador.');
    final b = req.json;
    final lat = b['lat'], lng = b['lng'];
    if (lat is! num || lng is! num || (lat == 0 && lng == 0)) {
      return MockResponse.problem(422, 'Activa la ubicación para marcar.');
    }
    final list = _of(who);
    final open = list.where((p) => p.clockOut == null).firstOrNull;
    final now = _now();
    if (entering) {
      if (open != null) return MockResponse.problem(409, 'Ya marcaste tu entrada.');
      final p = _Punch('att-${who.$1}-${_seq++}', who.$1, who.$2, now, lat: lat.toDouble(), lng: lng.toDouble())
        ..inPhoto = b['photo_file_id'] as String?;
      list.add(p);
      return MockResponse.json(_json(p), status: 201);
    }
    if (open == null) return MockResponse.problem(409, 'No tienes una entrada abierta. Marca tu entrada primero.');
    open.clockOut = now.isBefore(open.clockIn) ? open.clockIn : now;
    open.outPhoto = b['photo_file_id'] as String? ?? open.outPhoto;
    for (final x in open.breaks.where((x) => x.end == null)) {
      x
        ..end = open.clockOut
        ..unfinished = true;
    }
    return MockResponse.json(_json(open));
  }

  MockResponse startBreak(MockRequest req, _Who who) {
    final open = _of(who).where((p) => p.clockOut == null).firstOrNull;
    if (open == null) return MockResponse.problem(409, 'Marca tu entrada antes de salir a comer.');
    if (open.breaks.any((b) => b.end == null)) {
      return MockResponse.problem(409, 'Ya tienes una pausa en curso. Marca tu regreso primero.');
    }
    final kind = '${req.json['kind']}';
    final today = _of(who).where((p) => _day(p.clockIn) == _day(open.clockIn));
    if (today.expand((p) => p.breaks).any((b) => b.kind == kind)) return MockResponse.problem(409, 'Ya marcaste esta pausa hoy.');
    open.breaks.add(_Break(kind, _now()));
    return MockResponse.json(_json(open));
  }

  MockResponse endBreak(MockRequest req, _Who who) {
    final open = _of(who).where((p) => p.clockOut == null).firstOrNull;
    final b = open?.breaks.where((b) => b.end == null).firstOrNull;
    if (open == null || b == null) return MockResponse.problem(409, 'No tienes una pausa en curso.');
    if (_now().difference(b.start) < const Duration(minutes: 1)) {
      open.breaks.remove(b);
    } else {
      b.end = _now();
    }
    return MockResponse.json(_json(open));
  }

  MockResponse day(MockRequest req, _Who who) {
    if (who.$3 != 'supervisor' && who.$3 != 'admin') return MockResponse.problem(403, 'No tienes permiso.');
    final date = req.query['date'] ?? _day(_now());
    final out = <Map<String, dynamic>>[];
    // Lo que marcó quien tiene la sesión y un par del equipo de limpieza.
    for (final p in _punches.values.expand((l) => l)) {
      if (_day(p.clockIn) == date) out.add(_json(p));
    }
    if (date == _day(_now())) {
      final n = _now();
      final today = DateTime(n.year, n.month, n.day);
      if (!out.any((r) => r['user_id'] == 'u-ana')) {
        final ana = _Punch('att-demo-ana', 'u-ana', 'Ana López', today.add(const Duration(hours: 6, minutes: 56)))
          ..breaks.add(_Break('breakfast', n.subtract(const Duration(minutes: 12))));
        out.add(_json(ana));
      }
      final marta = _Punch('att-demo-marta', 'u-marta', 'Marta Díaz', today.add(const Duration(hours: 7, minutes: 21)))
        ..breaks.add(_Break('breakfast', today.add(const Duration(hours: 9)), end: today.add(const Duration(hours: 9, minutes: 37))));
      out.add(_json(marta));
    }
    return MockResponse.json([
      for (final r in out) {...r, 'justification': null},
    ]);
  }

  // ── Llegadas tarde ───────────────────────────────────────

  static Map<String, dynamic> _justification(String id, String reason, String note, DateTime at) => {
    'id': id,
    'reason': reason,
    'note': note,
    'status': 'pending',
    'decided_by_name': null,
    'decided_at': null,
    'decision_note': null,
    'created_at': at.toUtc().toIso8601String(),
  };

  /// Dos del equipo que ya justificaron, para probar la revisión.
  late final _demoLate = () {
    final n = _now();
    DateTime at(int daysAgo, int h, int m) => DateTime(n.year, n.month, n.day - daysAgo, h, m);
    return [
      _Punch('att-late-marta', 'u-marta', 'Marta Díaz', at(1, 7, 25), clockOut: at(1, 15, 4))
        ..justification = _justification('just-marta', 'traffic', 'Hubo un choque en la carretera y la camioneta no avanzaba.', at(1, 7, 31)),
      _Punch('att-late-luis', 'u-luis', 'Luis Hernández', at(2, 8, 10), clockOut: at(2, 15, 0))
        ..justification = {
          ..._justification('just-luis', 'medical', 'Tenía cita en el IGSS a las 6:30.', at(2, 8, 14)),
          'status': 'accepted',
          'decided_by_name': 'Carlos Rivas',
          'decided_at': at(2, 9, 0).toUtc().toIso8601String(),
        },
    ];
  }();

  List<_Punch> get _justified => [
    ..._demoLate,
    ..._punches.values.expand((l) => l).where((p) => p.justification != null),
  ]..sort((a, b) => '${b.justification!['created_at']}'.compareTo('${a.justification!['created_at']}'));

  MockResponse justify(MockRequest req, _Who who) {
    final p = _of(who).where((x) => x.id == req.pathParams['record_id']).firstOrNull;
    if (p == null) return MockResponse.problem(404, 'El marcaje no existe.');
    if (p.justification != null && p.justification!['status'] != 'pending') {
      return MockResponse.problem(409, 'Esta justificación ya tiene respuesta.');
    }
    if (_json(p)['can_justify'] != true) return MockResponse.problem(422, 'Este marcaje no cuenta como llegada tarde.');
    final note = '${req.json['note'] ?? ''}'.trim();
    if (note.length < 5) return MockResponse.problem(422, 'Cuenta en pocas palabras qué pasó.');
    final first = p.justification == null;
    p.justification = _justification(p.justification?['id'] as String? ?? 'just-${p.id}', '${req.json['reason']}', note, _now());
    if (first) {
      for (final user in const ['u-sofia', 'u-carlos']) {
        if (user == who.$1) continue;
        mockNotify?.call(user, {
          'type': 'attendance_justified',
          'title': '${who.$2} justificó su llegada tarde',
          'body': 'Entró ${_minutesLate(p)} min tarde. Revisa si es válida.',
          'data': {'app_route': '/attendance/justifications'},
        });
      }
    }
    return MockResponse.json(_json(p));
  }

  bool _reviews(_Who who) => who.$3 == 'supervisor' || who.$3 == 'admin';

  MockResponse justifications(MockRequest req, _Who who) {
    if (!_reviews(who)) return MockResponse.problem(403, 'No tienes permiso.');
    final list = _justified;
    return MockResponse.json({
      'items': [for (final p in list) _json(p)],
      'pending': list.where((p) => p.justification!['status'] == 'pending').length,
    });
  }

  MockResponse decideJustification(MockRequest req, _Who who) {
    if (!_reviews(who)) return MockResponse.problem(403, 'No tienes permiso.');
    final p = _justified.where((x) => x.justification!['id'] == req.pathParams['id']).firstOrNull;
    if (p == null) return MockResponse.problem(404, 'La justificación no existe.');
    if (p.userId == who.$1) return MockResponse.problem(403, 'No puedes decidir sobre tu propia justificación.');
    final b = req.json;
    if (p.justification!['status'] != 'pending' && b['change'] != true) {
      return MockResponse.problem(409, 'Esta justificación ya tiene respuesta.');
    }
    final accept = b['accept'] == true;
    final note = '${b['note'] ?? ''}'.trim();
    if (!accept && note.length < 3) return MockResponse.problem(422, 'Escribe por qué no es válida. Lo verá el colaborador.');
    p.justification = {
      ...p.justification!,
      'status': accept ? 'accepted' : 'rejected',
      'decided_by_name': who.$2,
      'decided_at': _now().toUtc().toIso8601String(),
      'decision_note': note.isEmpty ? null : note,
    };
    mockNotify?.call(p.userId, {
      'type': 'attendance_justification_decided',
      'title': accept ? 'Aceptaron tu justificación' : 'No aceptaron tu justificación',
      'body': 'Es sobre tu llegada tarde del ${_day(p.clockIn)}.',
      'data': {'app_route': '/attendance'},
    });
    return MockResponse.json(_json(p));
  }

  MockResponse payslips(MockRequest req, _Who who) {
    if (!_employee(who)) return MockResponse.problem(404, 'No tienes ficha laboral.');
    final now = _now();
    final items = <Map<String, dynamic>>[];
    var start = now.day > 15 ? DateTime(now.year, now.month, 1) : DateTime(now.year, now.month - 1, 16);
    for (var i = 0; i < 4; i++) {
      final end = start.day == 1 ? DateTime(start.year, start.month, 15) : DateTime(start.year, start.month + 1, 0);
      final base = who.$3 == 'cleaner' ? 2475.0 + i * 165 : 3900.0;
      final incentives = i == 1 ? 250.0 : 0.0;
      final igss = ((base) * 0.0483 * 100).roundToDouble() / 100;
      final gross = base + incentives + 125;
      const months = [
        'enero',
        'febrero',
        'marzo',
        'abril',
        'mayo',
        'junio',
        'julio',
        'agosto',
        'septiembre',
        'octubre',
        'noviembre',
        'diciembre',
      ];
      items.add({
        'id': 'pay-${who.$1}-$i',
        'period_name': 'Quincena ${start.day}–${end.day} ${months[start.month - 1].substring(0, 3)} ${start.year}',
        'period_start': _day(start),
        'period_end': _day(end),
        'period_status': 'closed',
        'pay_type': who.$3 == 'cleaner' ? 'per_cleaning' : 'fixed_monthly',
        'days_worked': 10,
        'hours_worked': 80,
        'cleanings_count': who.$3 == 'cleaner' ? 15 + i : 0,
        'base_amount': base,
        'overtime_amount': 0,
        'incentives_amount': incentives,
        'other_earnings': 0,
        'incentive_bonus_amount': 125,
        'bonus14_amount': 0,
        'aguinaldo_amount': 0,
        'igss_employee': igss,
        'other_deductions': i == 2 ? 50 : 0,
        'gross_amount': gross,
        'net_amount': gross - igss - (i == 2 ? 50 : 0),
        'payslip_url': null,
      });
      start = start.day == 1 ? DateTime(start.year, start.month - 1, 16) : DateTime(start.year, start.month, 1);
    }
    return MockResponse.json({'items': items, 'next_cursor': null});
  }

  List<Map<String, dynamic>> _actions(_Who who) {
    if (who.$1 != 'u-ana') return const [];
    final now = _now();
    final a = <Map<String, dynamic>>[
      {
        'id': 'disc-1',
        'type': 'verbal',
        'occurred_on': _day(now.subtract(const Duration(days: 2))),
        'description':
            'En la limpieza de OLI-3B quedó la llave en la caja equivocada. Recuerda devolverla siempre a la caja de la propiedad.',
        'issued_by_name': 'Sofía Méndez',
        'attachments': const [],
        'acknowledged_at': null,
        'acknowledgement_note': null,
      },
      {
        'id': 'disc-0',
        'type': 'written',
        'occurred_on': _day(now.subtract(const Duration(days: 41))),
        'description': 'Llegada 40 minutos tarde a la limpieza de salida sin avisar al supervisor.',
        'issued_by_name': 'Carlos Rivas',
        'attachments': const [],
        'acknowledged_at': now.subtract(const Duration(days: 40)).toUtc().toIso8601String(),
        'acknowledgement_note': 'Tuve un problema con el bus. Ya avisé al supervisor.',
      },
    ];
    for (final x in a) {
      final ack = _acks[x['id']];
      if (ack != null) {
        x['acknowledged_at'] = ack.$1.toUtc().toIso8601String();
        x['acknowledgement_note'] = ack.$2;
      }
    }
    return a;
  }

  MockResponse disciplinary(MockRequest req, _Who who) => MockResponse.json({'items': _actions(who), 'next_cursor': null});

  MockResponse acknowledge(MockRequest req, _Who who) {
    final id = req.pathParams['action_id'];
    final action = _actions(who).where((a) => a['id'] == id).firstOrNull;
    if (action == null) return MockResponse.problem(404, 'La acción no existe.');
    if (action['acknowledged_at'] != null) return MockResponse.problem(422, 'Ya confirmaste esta acción.');
    final note = req.json['note'];
    _acks[id!] = (_now(), note is String && note.isNotEmpty ? note : null);
    return MockResponse.json(_actions(who).firstWhere((a) => a['id'] == id));
  }

  (DateTime, DateTime) _span(String range) {
    final n = _now();
    final today = DateTime(n.year, n.month, n.day);
    return switch (range) {
      'week' => (today.subtract(Duration(days: today.weekday - 1)), today),
      'month' => (DateTime(today.year, today.month, 1), today),
      '30d' => (today.subtract(const Duration(days: 29)), today),
      _ => (today.subtract(const Duration(days: 6)), today),
    };
  }

  List<Map<String, dynamic>> _perDay(DateTime from, DateTime to, int seed) {
    final rnd = Random(seed);
    return [
      for (var d = from; !d.isAfter(to); d = d.add(const Duration(days: 1)))
        {'date': _day(d), 'count': d.weekday > 5 ? rnd.nextInt(2) : 1 + rnd.nextInt(3)},
    ];
  }

  static const _team = [
    ('u-ana', 'Ana López', 'Colaborador de limpieza', 'cleaner', 1.0),
    ('u-marta', 'Marta Díaz', 'Colaborador de limpieza', 'cleaner', 0.86),
    ('u-pedro', 'Pedro Coc', 'Colaborador de limpieza', 'cleaner', 0.7),
    ('u-rosa', 'Rosa Tum', 'Colaborador de limpieza', 'cleaner', 0.55),
    ('u-luis', 'Luis Pérez', 'Mantenimiento', 'maintenance', 0.4),
  ];

  Map<String, dynamic> _person((String, String, String, String, double) p, int days, {double factor = 1}) {
    final cleanings = (days * 1.6 * p.$5 * factor).round();
    return {
      'id': p.$1,
      'employee_id': 'emp-${p.$1}',
      'name': p.$2,
      'role': p.$3,
      'role_key': p.$4,
      'cleanings': p.$4 == 'maintenance' ? 0 : cleanings,
      'on_time': (82 + 16 * p.$5).round().clamp(0, 100),
      'avg_minutes': (96 - 22 * p.$5).round(),
      'late': cleanings == 0 ? 0 : (cleanings * (1 - p.$5) * 0.25).round(),
      'returned': p.$5 < 0.7 ? 1 : 0,
      'checklist_compliance': (90 + 9.5 * p.$5 * 10).round() / 10,
      'tickets_reported': p.$4 == 'maintenance' ? 3 : (p.$5 * 2).round(),
      'team_cleanings': p.$4 == 'maintenance' ? 0 : cleanings ~/ 2,
      'rework_minutes': p.$5 < 0.7 ? 12 : 0,
      'areas': [
        if (p.$4 != 'maintenance' && cleanings > 3) ...[
          {'area': 'Baño', 'cleanings': cleanings ~/ 3, 'avg_minutes': (34 - 9 * p.$5).round()},
          {'area': 'Cocina', 'cleanings': max(1, cleanings ~/ 5), 'avg_minutes': (41 - 11 * p.$5).round()},
        ],
      ],
    };
  }

  List<Map<String, dynamic>> _ranked(int days, {double factor = 1}) {
    final list = [for (final p in _team) _person(p, days, factor: factor)];
    final byRole = <String, int>{};
    final totals = <String, int>{};
    for (final p in list) {
      totals[p['role_key'] as String] = (totals[p['role_key'] as String] ?? 0) + 1;
    }
    for (final p in list) {
      final k = p['role_key'] as String;
      byRole[k] = (byRole[k] ?? 0) + 1;
      p['rank'] = byRole[k];
      p['rank_of'] = totals[k];
    }
    return list;
  }

  MockResponse myMetrics(MockRequest req, _Who who) {
    final range = req.query['range'] ?? '7d';
    final (from, to) = _span(range);
    final days = to.difference(from).inDays + 1;
    final team = _ranked(days);
    final me =
        team.where((p) => p['id'] == who.$1).firstOrNull ??
        {..._person((who.$1, who.$2, 'Colaborador', who.$3, 0.8), days), 'rank': 1, 'rank_of': 1};
    final prev = _person((who.$1, who.$2, '', who.$3, 0.8), days, factor: 0.85);
    final cleanings = (me['cleanings'] as int);
    final monthCleanings = range == 'month' ? cleanings : (cleanings * 30 / max(days, 1)).round();
    return MockResponse.json({
      'range': range,
      'from': _day(from),
      'to': _day(to),
      'me': me,
      'previous': prev,
      'per_day': _perDay(from, to, who.$1.hashCode),
      'goals': [
        {
          'id': 'goal-1',
          'title': 'Limpiezas del mes',
          'target': 30,
          'current': monthCleanings,
          'unit': 'limpiezas',
          'reward': 'Q250',
          'lower_is_better': false,
          'met': monthCleanings >= 30,
          'period': 'Este mes',
        },
        {
          'id': 'goal-2',
          'title': 'Sin retrasos en el mes',
          'target': 1,
          'current': me['late'],
          'unit': 'retrasos',
          'reward': 'Q100',
          'lower_is_better': true,
          'met': (me['late'] as int) <= 1,
          'period': 'Este mes',
        },
      ],
    });
  }

  MockResponse team(MockRequest req, _Who who) {
    if (who.$3 != 'supervisor' && who.$3 != 'admin' && who.$3 != 'owner') {
      return MockResponse.problem(403, 'No tienes permiso.');
    }
    final range = req.query['range'] ?? '7d';
    final (from, to) = _span(range);
    final people = _ranked(to.difference(from).inDays + 1);
    final total = people.fold<int>(0, (a, p) => a + (p['cleanings'] as int));
    return MockResponse.json({
      'range': range,
      'from': _day(from),
      'to': _day(to),
      'people': people,
      'totals': {'cleanings': total, 'on_time': 91, 'avg_minutes': 82, 'late': 3, 'returned': 2},
    });
  }

  MockResponse report(MockRequest req, _Who who) {
    if (who.$3 != 'owner' && who.$3 != 'admin' && who.$3 != 'supervisor') {
      return MockResponse.problem(403, 'No tienes permiso.');
    }
    final n = _now();
    final month = req.query['month'] ?? '${n.year}-${n.month.toString().padLeft(2, '0')}';
    final parts = month.split('-').map(int.parse).toList();
    final days = DateTime(parts[0], parts[1] + 1, 0).day;
    final rnd = Random(month.hashCode);
    final props = mockPropertyOptions.take(who.$3 == 'owner' ? 3 : 6).toList();
    final list = [
      for (final p in props)
        () {
          final nights = 8 + rnd.nextInt(days - 8);
          return {
            'code': p.$2,
            'name': p.$3,
            'nights_booked': nights,
            'occupancy': (100 * nights / days).round(),
            'cleanings': (nights / 2.4).round(),
            'tickets': rnd.nextInt(4),
            'avg_resolution_hours': rnd.nextInt(3) == 0 ? 0 : 2 + rnd.nextInt(40) / 2,
          };
        }(),
    ];
    final withHours = list.where((p) => (p['avg_resolution_hours'] as num) > 0).toList();
    return MockResponse.json({
      'month': month,
      'days': days,
      'totals': {
        'occupancy': list.isEmpty ? 0 : (list.fold<int>(0, (a, p) => a + (p['occupancy'] as int)) / list.length).round(),
        'cleanings': list.fold<int>(0, (a, p) => a + (p['cleanings'] as int)),
        'tickets': list.fold<int>(0, (a, p) => a + (p['tickets'] as int)),
        'avg_resolution_hours': withHours.isEmpty
            ? 0
            : withHours.fold<double>(0, (a, p) => a + (p['avg_resolution_hours'] as num).toDouble()) / withHours.length,
      },
      'properties': list,
    });
  }
}
