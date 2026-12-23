part of 'tasks_mock_routes.dart';

/// Blancos, compras y control de sucios simulados: comparten existencias y
/// custodia con el resto del inventario simulado.
extension _LinensMock on _MockTasksApi {
  bool _costs((String, String, String) who) => _MockTasksApi._manager(who);

  double _held(String item) => _custody.values.fold(0, (a, c) => a + (c[item] ?? 0));

  Map<String, dynamic>? _lastPurchase(String item) =>
      ([
              for (final p in _purchases)
                if (p['voided_at'] == null)
                  for (final l in p['items'] as List)
                    if ((l as Map)['item_id'] == item) {...p, 'unit_cost': l['unit_cost']},
            ]..sort((a, b) => '${b['purchased_on']}'.compareTo('${a['purchased_on']}')))
          .firstOrNull;

  MockResponse linens(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    return MockResponse.json([
      for (final c in _items.where((c) => c.$4 == 'linens'))
        () {
          final last = _costs(who) ? _lastPurchase(c.$1) : null;
          return {
            'item_id': c.$1,
            'sku': c.$2,
            'name': c.$3,
            'unit': c.$5,
            'min': _mins[c.$1] ?? 10,
            'available': _stock[c.$1] ?? 0,
            'custody': _held(c.$1),
            'dirty': _dirty[c.$1] ?? 0,
            'washing': _washing[c.$1] ?? 0,
            'last_cost': last?['unit_cost'],
            'last_supplier': last?['supplier'],
            'last_date': last?['purchased_on'],
            'last_purchase_id': last?['id'],
          };
        }(),
    ]);
  }

  MockResponse updateItem(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    if (!_MockTasksApi._manager(who)) return MockResponse.problem(403, 'No tienes permiso para editar artículos.');
    final i = _items.indexWhere((c) => c.$1 == req.pathParams['id']);
    if (i < 0) return MockResponse.problem(404, 'El artículo no existe.');
    final c = _items[i];
    _items[i] = (c.$1, c.$2, '${req.json['name'] ?? c.$3}', c.$4, '${req.json['unit'] ?? c.$5}', c.$6);
    if (req.json['min'] is num) _mins[c.$1] = (req.json['min'] as num).toDouble();
    return MockResponse.json({'id': c.$1});
  }

  MockResponse laundry(MockRequest req) {
    if (_who(req) == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    return MockResponse.json({
      'rows': [
        for (final c in _items)
          if ((_dirty[c.$1] ?? 0) > 0 || (_washing[c.$1] ?? 0) > 0)
            {
              'item_id': c.$1,
              'item_name': c.$3,
              'category': c.$4,
              'unit': c.$5,
              'warehouse_id': 'wh-central',
              'warehouse': 'Bodega central',
              'dirty': _dirty[c.$1] ?? 0,
              'washing': _washing[c.$1] ?? 0,
              'updated_at': _iso(),
            },
      ],
      'movements': _laundryLog,
    });
  }

  void _logLaundry(String type, String item, double qty, String person, {int? task, String? note}) {
    _laundryLog.insert(0, {
      'id': 'lm-${_laundryLog.length}',
      'at': _iso(),
      'type': type,
      'item_id': item,
      'item_name': _item_(item)!.$3,
      'qty': qty,
      'warehouse': 'Bodega central',
      'person': person,
      'task_number': task,
      'note': note,
    });
  }

  MockResponse moveLaundry(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    final action = '${req.json['action']}';
    final source = '${req.json['source']}';
    final note = req.json['note'] as String?;
    if (action == 'discard') {
      if (!_MockTasksApi._manager(who)) return MockResponse.problem(403, 'No puedes registrar ese movimiento.');
      if (note == null) return MockResponse.problem(422, 'Escribe el motivo de la baja.');
    }
    final from = switch ((action, source)) {
      ('soiled', 'custody') => _custodyOf(who.$1),
      ('soiled', _) => _stock,
      ('wash', _) => _dirty,
      (_, 'dirty') => _dirty,
      _ => _washing,
    };
    final to = switch (action) {
      'soiled' => _dirty,
      'wash' => _washing,
      'clean' => _stock,
      _ => null,
    };
    final lines = {
      for (final l in (req.json['items'] as List? ?? const []).whereType<Map>())
        '${l['item_id']}': (l['qty'] as num).toDouble(),
    };
    if (lines.isEmpty) return MockResponse.problem(422, 'Agrega al menos un artículo.');
    if (lines.entries.any((e) => (from[e.key] ?? 0) < e.value)) {
      return MockResponse.problem(422, 'No hay tantas piezas en ese estado.');
    }
    for (final e in lines.entries) {
      from[e.key] = from[e.key]! - e.value;
      if (source == 'custody' && from[e.key]! <= 0.0005) from.remove(e.key);
      if (to != null) to[e.key] = (to[e.key] ?? 0) + e.value;
      _logLaundry(action, e.key, e.value, who.$2, note: note);
    }
    return MockResponse.noContent();
  }

  MockResponse purchases(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    if (!_costs(who)) return MockResponse.problem(403, 'No tienes permiso para ver las compras.');
    return MockResponse.json(
      [..._purchases]..sort((a, b) => '${b['purchased_on']}'.compareTo('${a['purchased_on']}')),
    );
  }

  MockResponse createPurchase(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    if (!_costs(who)) return MockResponse.problem(403, 'No tienes permiso para registrar compras.');
    final body = req.json;
    final lines = <Map<String, dynamic>>[];
    for (final l in (body['items'] as List).whereType<Map>()) {
      var id = l['item_id'] as String?;
      if (l['new_item'] case final Map n) {
        id = 'it-new-${_items.length}';
        _items.add((id, '', '${n['name']}', '${n['category']}', '${n['unit']}', 0));
        _mins[id] = 0;
      }
      final item = _item_('$id');
      if (item == null) return MockResponse.problem(422, 'Ese artículo no existe o está inactivo.');
      final qty = (l['qty'] as num).toDouble();
      _stock[item.$1] = (_stock[item.$1] ?? 0) + qty;
      lines.add(_purchaseLine(item, qty, (l['unit_cost'] as num).toDouble()));
    }
    final purchase = _purchase(
      id: 'pu-${_purchases.length + 1}',
      on: '${body['purchased_on']}',
      supplier: '${body['supplier']}',
      number: body['invoice_number'] as String?,
      note: body['note'] as String?,
      by: who.$2,
      lines: lines,
      files: (body['invoice_file_ids'] as List? ?? const []).cast<String>(),
    );
    _purchases.add(purchase);
    return MockResponse.json(purchase, status: 201);
  }

  MockResponse updatePurchase(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    final p = _purchases.where((p) => p['id'] == req.pathParams['id']).firstOrNull;
    if (p == null || !_costs(who)) return MockResponse.problem(404, 'La compra no existe.');
    for (final k in ['purchased_on', 'supplier', 'invoice_number', 'note']) {
      if (req.json.containsKey(k)) p[k] = req.json[k];
    }
    (p['invoices'] as List).addAll([
      for (final f in req.json['add_invoice_file_ids'] as List? ?? const []) {'id': f, 'content_type': 'image/jpeg'},
    ]);
    return MockResponse.json(p);
  }

  MockResponse voidPurchase(MockRequest req) {
    final who = _who(req);
    if (who == null) return MockResponse.problem(401, 'Token inválido o expirado.');
    final p = _purchases.where((p) => p['id'] == req.pathParams['id']).firstOrNull;
    if (p == null || !_costs(who)) return MockResponse.problem(404, 'La compra no existe.');
    if (p['voided_at'] != null) return MockResponse.problem(422, 'Esa compra ya está anulada.');
    final lines = (p['items'] as List).cast<Map<String, dynamic>>();
    if (lines.any((l) => (_stock[l['item_id']] ?? 0) < (l['qty'] as double))) {
      return MockResponse.problem(422, 'No se puede anular: parte de lo comprado ya salió de la bodega.');
    }
    for (final l in lines) {
      _stock['${l['item_id']}'] = _stock['${l['item_id']}']! - (l['qty'] as double);
    }
    p['voided_at'] = _iso();
    return MockResponse.noContent();
  }

  Map<String, dynamic> _purchaseLine(_CatalogItem item, double qty, double cost) => {
    'item_id': item.$1,
    'item_name': item.$3,
    'category': item.$4,
    'unit': item.$5,
    'qty': qty,
    'unit_cost': cost,
  };

  Map<String, dynamic> _purchase({
    required String id,
    required String on,
    required String supplier,
    required String by,
    required List<Map<String, dynamic>> lines,
    String? number,
    String? note,
    List<String> files = const [],
  }) => {
    'id': id,
    'purchased_on': on,
    'supplier': supplier,
    'invoice_number': number,
    'note': note,
    'warehouse_id': 'wh-central',
    'warehouse': 'Bodega central',
    'items': lines,
    'invoices': [for (final f in files) {'id': f, 'content_type': 'image/jpeg'}],
    'total': lines.fold<double>(0, (a, l) => a + (l['qty'] as double) * (l['unit_cost'] as double)),
    'created_by': by,
    'created_at': _iso(),
    'voided_at': null,
  };

  /// Un poco de historia para que las pantallas no salgan vacías.
  void _seedLinens() {
    _custodyOf('u-ana');
    _dirty.addAll({'it-toa-ban': 8, 'it-sab-que': 3});
    _washing.addAll({'it-toa-man': 6, 'it-sab-que': 2});
    String day(int ago) => _now().subtract(Duration(days: ago)).toIso8601String().substring(0, 10);
    _purchases.addAll([
      _purchase(
        id: 'pu-1',
        on: day(75),
        supplier: 'Textiles Mayab, zona 4',
        number: 'A-10482',
        by: 'Carlos Rivas',
        lines: [_purchaseLine(_item_('it-toa-ban')!, 40, 48), _purchaseLine(_item_('it-toa-man')!, 40, 22.5)],
      ),
      _purchase(
        id: 'pu-2',
        on: day(20),
        supplier: 'Cemaco Pradera',
        number: 'FEL-77120',
        note: 'Garantía de 6 meses.',
        by: 'Sofía Méndez',
        lines: [_purchaseLine(_item_('it-sab-que')!, 12, 285)],
      ),
    ]);
    _logLaundry('soiled', 'it-toa-ban', 8, 'Ana López');
    _logLaundry('wash', 'it-toa-man', 6, 'Marta Díaz');
  }
}
