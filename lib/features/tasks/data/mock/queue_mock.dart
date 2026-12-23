part of 'tasks_mock_routes.dart';

/// Cola del día simulada (fase07 §4.5): las limpiezas de salida se ponen
/// listas a su hora de salida (como si el huésped saliera puntual); las demás
/// esperan a que alguien las marque listas.
extension _QueueMock on _MockTasksApi {
  List<Map<String, dynamic>> _todayFor((String, String, String) who) {
    final now = _now();
    final people = _MockTasksApi._manager(who) || who.$3 == 'housekeeper' ? _team : [who];
    return [
      for (final p in people)
        for (final t in mockAgenda(now, today: now, userId: p.$1, assigneeName: p.$2))
          if (t['type'] != 'maintenance') _tasks.putIfAbsent('${t['id']}', () => t),
    ];
  }

  DateTime _at(String hhmm) {
    final now = _now();
    final p = hhmm.split(':').map(int.parse).toList();
    return DateTime(now.year, now.month, now.day, p[0], p[1]);
  }

  Map<String, dynamic> _entry(Map<String, dynamic> t) {
    final code = t['reservation_code'] as String?;
    return {
      ..._read(t),
      'ready_at': t['ready_at'],
      'due_at': t['end'] == null ? null : _at('${t['end']}').toUtc().toIso8601String(),
      'reservation': code == null
          ? null
          : {
              'id': null,
              'code': code,
              'guest_name': null,
              'check_out_time': t['start'],
              'checked_out_at': t['ready_at'],
            },
      'next_arrival': null,
    };
  }

  void _autoReady(Map<String, dynamic> t) {
    if (t['ready_at'] != null || t['type'] != 'checkout_cleaning' || t['start'] == null) return;
    final out = _at('${t['start']}');
    if (!out.isAfter(_now())) t['ready_at'] = out.toUtc().toIso8601String();
  }

  MockResponse queue(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    final waiting = <Map<String, dynamic>>[];
    final ready = <Map<String, dynamic>>[];
    final doing = <Map<String, dynamic>>[];
    final done = <Map<String, dynamic>>[];
    for (final t in _todayFor(who)) {
      _autoReady(t);
      final status = t['status'];
      final e = _entry(t);
      if (status == 'cancelled') continue;
      if (status == 'in_progress') {
        doing.add(e);
      } else if (status == 'done' || status == 'validated') {
        done.add(e);
      } else if (t['ready_at'] != null) {
        ready.add(e);
      } else {
        waiting.add(e);
      }
    }
    ready.sort((a, b) => '${a['ready_at']}'.compareTo('${b['ready_at']}'));
    waiting.sort((a, b) => '${a['start']}'.compareTo('${b['start']}'));
    return MockResponse.json({
      'date': TasksRemoteDataSource.isoDate(_now()),
      'waiting': waiting,
      'ready': ready,
      'in_progress': doing,
      'done': done,
    });
  }

  MockResponse takeNext(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    final today = _todayFor(who)..forEach(_autoReady);
    final candidates = [
      for (final t in today)
        if ((t['status'] == 'pending' || t['status'] == 'returned') && t['ready_at'] != null) t,
    ]..sort((a, b) => '${a['ready_at']}'.compareTo('${b['ready_at']}'));
    final free = candidates.where((t) => t['assignee_id'] == null || t['assignee_id'] == who.$1).firstOrNull;
    if (free == null) return MockResponse.problem(404, 'No hay limpiezas listas sin responsable en tus propiedades.');
    free
      ..['assignee_id'] = who.$1
      ..['assignee_name'] = who.$2;
    return MockResponse.json(_read(free));
  }

  MockResponse markReady(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    final t = _tasks[req.pathParams['id']];
    if (t == null) return MockResponse.problem(404, 'La tarea no existe.');
    if (t['status'] != 'pending' && t['status'] != 'returned') {
      return MockResponse.problem(422, 'La tarea no está en un estado que permita esto.');
    }
    if (t['ready_at'] != null) return MockResponse.problem(422, 'La tarea ya estaba lista.');
    t['ready_at'] = _now().toUtc().toIso8601String();
    return MockResponse.json(_read(t));
  }
}
