import 'package:argos_app/features/inventory/models/my_inventory.dart';

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse('$v');

Iterable<Map<String, dynamic>> _maps(Object? v) =>
    (v as List? ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m));

/// Cantidad sin decimales de más: "4", "2.50".
String formatQty(double v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(2);

/// "1 juego", "6 unidades", "4 pares".
String qtyWithUnit(double v, String unit) {
  final plural = v == 1 || unit.isEmpty || unit.endsWith('s')
      ? unit
      : 'aeiouáéó'.contains(unit[unit.length - 1])
      ? '${unit}s'
      : '${unit}es';
  return '${formatQty(v)} $plural'.trim();
}

/// Un blanco con su disponibilidad y su última compra (`GET /inventory/linens`).
/// El precio y la compra vienen vacíos sin el permiso `inventory.costs`.
class Linen {
  const Linen({
    required this.itemId,
    required this.name,
    required this.unit,
    required this.min,
    required this.available,
    required this.custody,
    required this.dirty,
    required this.washing,
    this.lastCost,
    this.lastSupplier,
    this.lastDate,
  });

  factory Linen.fromJson(Map<String, dynamic> j) => Linen(
    itemId: '${j['item_id']}',
    name: '${j['name']}',
    unit: '${j['unit'] ?? ''}',
    min: _num(j['min']),
    available: _num(j['available']),
    custody: _num(j['custody']),
    dirty: _num(j['dirty']),
    washing: _num(j['washing']),
    lastCost: (j['last_cost'] as num?)?.toDouble(),
    lastSupplier: j['last_supplier'] as String?,
    lastDate: _date(j['last_date']),
  );

  final String itemId;
  final String name;
  final String unit;
  final double min;

  /// Limpio y en bodega.
  final double available;

  /// En manos de colaboradores.
  final double custody;
  final double dirty;
  final double washing;
  final double? lastCost;
  final String? lastSupplier;
  final DateTime? lastDate;

  double get total => available + custody + dirty + washing;
  bool get isLow => min > 0 && available < min;
}

/// Lo sucio y en lavandería de un artículo en una bodega.
class LaundryRow {
  const LaundryRow({
    required this.itemId,
    required this.name,
    required this.category,
    required this.unit,
    required this.warehouseId,
    required this.warehouse,
    required this.dirty,
    required this.washing,
  });

  factory LaundryRow.fromJson(Map<String, dynamic> j) => LaundryRow(
    itemId: '${j['item_id']}',
    name: '${j['item_name']}',
    category: InventoryCategory.parse(j['category'] as String?),
    unit: '${j['unit'] ?? ''}',
    warehouseId: '${j['warehouse_id']}',
    warehouse: '${j['warehouse']}',
    dirty: _num(j['dirty']),
    washing: _num(j['washing']),
  );

  final String itemId;
  final String name;
  final InventoryCategory category;
  final String unit;
  final String warehouseId;
  final String warehouse;
  final double dirty;
  final double washing;
}

/// Un paso del control de sucios.
class LaundryMovement {
  const LaundryMovement({
    required this.type,
    required this.name,
    required this.qty,
    required this.at,
    this.person,
    this.taskNumber,
    this.note,
  });

  factory LaundryMovement.fromJson(Map<String, dynamic> j) => LaundryMovement(
    type: '${j['type']}',
    name: '${j['item_name']}',
    qty: _num(j['qty']),
    at: DateTime.tryParse('${j['at']}')?.toLocal() ?? DateTime.now(),
    person: j['person'] as String?,
    taskNumber: (j['task_number'] as num?)?.toInt(),
    note: j['note'] as String?,
  );

  /// soiled, wash, clean o discard.
  final String type;
  final String name;
  final double qty;
  final DateTime at;
  final String? person;
  final int? taskNumber;
  final String? note;

  String get label => switch (type) {
    'soiled' => 'Quedó sucio',
    'wash' => 'A lavandería',
    'clean' => 'Volvió limpio',
    _ => 'Dado de baja',
  };
}

/// `GET /inventory/laundry`.
class LaundryBoard {
  const LaundryBoard({required this.rows, required this.movements});

  factory LaundryBoard.fromJson(Map<String, dynamic> j) => LaundryBoard(
    rows: [for (final r in _maps(j['rows'])) LaundryRow.fromJson(r)],
    movements: [for (final m in _maps(j['movements'])) LaundryMovement.fromJson(m)],
  );

  final List<LaundryRow> rows;
  final List<LaundryMovement> movements;

  double get dirty => rows.fold(0, (a, r) => a + r.dirty);
  double get washing => rows.fold(0, (a, r) => a + r.washing);
}

/// Pasos del control de sucios (`POST /inventory/laundry`).
enum LaundryAction {
  soiled('Marcar sucios', 'Listo, quedaron como sucios.'),
  wash('Mandar a lavandería', 'Enviados a lavandería.'),
  clean('Recibir limpios', 'Ya están limpios en la bodega.'),
  discard('Dar de baja', 'Dados de baja.');

  const LaundryAction(this.title, this.done);

  final String title;
  final String done;
}

class PurchaseLine {
  const PurchaseLine({
    required this.itemId,
    required this.name,
    required this.category,
    required this.unit,
    required this.qty,
    required this.unitCost,
  });

  factory PurchaseLine.fromJson(Map<String, dynamic> j) => PurchaseLine(
    itemId: '${j['item_id']}',
    name: '${j['item_name']}',
    category: InventoryCategory.parse(j['category'] as String?),
    unit: '${j['unit'] ?? ''}',
    qty: _num(j['qty']),
    unitCost: _num(j['unit_cost']),
  );

  final String itemId;
  final String name;
  final InventoryCategory category;
  final String unit;
  final double qty;
  final double unitCost;
}

class PurchaseInvoice {
  const PurchaseInvoice({required this.fileId, required this.contentType});

  final String fileId;
  final String contentType;

  bool get isImage => contentType.startsWith('image/');
}

/// Una compra con su fecha, lugar, precio y factura.
class Purchase {
  const Purchase({
    required this.id,
    required this.purchasedOn,
    required this.supplier,
    required this.warehouse,
    required this.items,
    required this.invoices,
    required this.total,
    this.invoiceNumber,
    this.note,
    this.createdBy,
    this.voided = false,
  });

  factory Purchase.fromJson(Map<String, dynamic> j) => Purchase(
    id: '${j['id']}',
    purchasedOn: _date(j['purchased_on']) ?? DateTime.now(),
    supplier: '${j['supplier']}',
    warehouse: '${j['warehouse'] ?? ''}',
    items: [for (final l in _maps(j['items'])) PurchaseLine.fromJson(l)],
    invoices: [
      for (final f in _maps(j['invoices'])) PurchaseInvoice(fileId: '${f['id']}', contentType: '${f['content_type']}'),
    ],
    total: _num(j['total']),
    invoiceNumber: j['invoice_number'] as String?,
    note: j['note'] as String?,
    createdBy: j['created_by'] as String?,
    voided: j['voided_at'] != null,
  );

  final String id;
  final DateTime purchasedOn;

  /// Lugar de compra.
  final String supplier;
  final String warehouse;
  final List<PurchaseLine> items;
  final List<PurchaseInvoice> invoices;
  final double total;
  final String? invoiceNumber;
  final String? note;
  final String? createdBy;
  final bool voided;

  String get summary => items.map((l) => '${formatQty(l.qty)} ${l.name}').join(', ');
}

/// Una línea de una compra nueva: un artículo que ya existe ([itemId]) o uno
/// que se da de alta con ella.
class PurchaseDraftLine {
  const PurchaseDraftLine({
    required this.name,
    required this.category,
    required this.unit,
    required this.qty,
    required this.unitCost,
    this.itemId,
  });

  final String? itemId;
  final String name;
  final InventoryCategory category;
  final String unit;
  final int qty;
  final double unitCost;

  double get total => qty * unitCost;

  Map<String, Object> toJson() => {
    if (itemId != null)
      'item_id': itemId!
    else
      'new_item': {'name': name, 'category': category.wire, 'unit': unit},
    'qty': qty,
    'unit_cost': unitCost,
  };
}
