import 'dart:async';

import 'package:argos_app/core/utils/date_labels.dart';
import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/hospitality/models/reservation.dart' show money;
import 'package:argos_app/features/inventory/data/inventory_repository.dart';
import 'package:argos_app/features/inventory/data/linens_repository.dart';
import 'package:argos_app/features/inventory/models/linens.dart';
import 'package:argos_app/features/inventory/models/my_inventory.dart';
import 'package:argos_app/features/inventory/presentation/pages/inventory_page.dart';
import 'package:argos_app/features/inventory/presentation/widgets/inventory_access.dart';
import 'package:argos_app/features/tickets/presentation/widgets/draft_photos.dart';
import 'package:argos_app/features/uploads/data/repositories/upload_queue.dart';
import 'package:argos_app/features/uploads/presentation/providers/upload_providers.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

/// Registrar una compra: artículos con su precio, lugar, fecha y factura. Al
/// guardar se suman a la bodega.
class PurchaseFormPage extends ConsumerStatefulWidget {
  const PurchaseFormPage({super.key, this.itemId});

  /// Artículo ya elegido (desde el detalle de un blanco).
  final String? itemId;

  @override
  ConsumerState<PurchaseFormPage> createState() => _PurchaseFormPageState();
}

class _PurchaseFormPageState extends ConsumerState<PurchaseFormPage> {
  final _lines = <PurchaseDraftLine>[];
  final _supplier = TextEditingController();
  final _number = TextEditingController();
  final _note = TextEditingController();
  final _invoice = DraftPhotos(const Uuid().v4(), entity: 'purchase');
  late final UploadQueue _queue = ref.read(uploadQueueProvider);
  var _date = DateUtils.dateOnly(DateTime.now());
  String? _warehouse;
  var _saving = false;
  var _sent = false;

  @override
  void initState() {
    super.initState();
    _queue;
    if (widget.itemId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_addLine(widget.itemId)));
    }
  }

  @override
  void dispose() {
    if (!_sent) unawaited(_invoice.discard(_queue));
    _supplier.dispose();
    _number.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _addLine([String? itemId]) async {
    final List<StockItem> items;
    try {
      items = (await ref.read(myInventoryProvider.future)).$1.stockIn('');
    } on Object catch (e) {
      if (mounted) showToast(context, inventoryError(e));
      return;
    }
    if (!mounted) return;
    final used = {for (final l in _lines) l.itemId};
    final line = await showArgosSheet<PurchaseDraftLine>(
      context,
      builder: (_) => _LineSheet(items: items.where((i) => !used.contains(i.id)).toList(), initial: itemId),
    );
    if (line != null) setState(() => _lines.add(line));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save(List<String> files) async {
    setState(() => _saving = true);
    try {
      await ref.read(linensRepositoryProvider).createPurchase(
        purchasedOn: _date,
        supplier: _supplier.text,
        lines: _lines,
        invoiceFileIds: files,
        warehouseId: _warehouse,
        invoiceNumber: _number.text,
        note: _note.text,
      );
      _sent = true;
      refreshInventory(ref);
      if (!mounted) return;
      showToast(context, 'Compra guardada. Ya está sumada a la bodega.');
      context.pop();
    } on Object catch (e) {
      if (mounted) showToast(context, inventoryError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = InventoryAccess.of(ref).currency;
    final photos = _invoice.of(ref);
    final uploading = !DraftPhotos.allUploaded(photos);
    final warehouses = ref.watch(myInventoryProvider).valueOrNull?.$1.warehouses ?? const [];
    final selected = _warehouse ?? warehouses.firstOrNull?.id;
    final total = _lines.fold<double>(0, (a, l) => a + l.total);
    final missing = _lines.isEmpty
        ? 'Agrega lo que compraste'
        : _supplier.text.trim().isEmpty
        ? 'Escribe el lugar de compra'
        : uploading
        ? 'Subiendo la factura…'
        : null;

    return FormScaffold(
      title: 'Registrar compra',
      subtitle: 'Lo que registres se suma a la bodega con su precio y factura.',
      onBack: () => context.pop(),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (missing != null) ...[
            Text(
              missing,
              textAlign: TextAlign.center,
              style: CustomTypography.bodySmall.copyWith(color: CustomColors.warning),
            ),
            const SizedBox(height: 10),
          ],
          PrimaryButton(
            label: total > 0 ? 'Guardar compra · ${money(total, currency)}' : 'Guardar compra',
            isLoading: _saving,
            onPressed: missing != null || _saving ? null : () => _save(DraftPhotos.fileIds(photos)),
          ),
        ],
      ),
      children: [
        const SectionHeader(title: 'Qué compraste'),
        const SizedBox(height: 10),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, l) in _lines.indexed)
                AppListTile(
                  leading: inventoryCategoryTile(l.category, size: 36),
                  title: l.name,
                  subtitle:
                      '${qtyWithUnit(l.qty.toDouble(), l.unit)} × ${money(l.unitCost, currency)} = ${money(l.total, currency)}'
                      '${l.itemId == null ? ' · nuevo' : ''}',
                  trailing: IconButton(
                    tooltip: 'Quitar ${l.name}',
                    icon: Icon(CustomIcons.close, size: 18, color: CustomColors.textMuted),
                    onPressed: () => setState(() => _lines.removeAt(i)),
                  ),
                ),
              AppListTile(icon: CustomIcons.add, title: 'Agregar artículo', showChevron: false, onTap: _addLine),
            ],
          ),
        ),
        const SizedBox(height: 22),
        LabeledField(
          label: 'Lugar de compra',
          field: AppTextField(
            controller: _supplier,
            hintText: 'Tienda o proveedor',
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: 'Fecha de compra',
          field: PickerField(icon: CustomIcons.calendar, text: DateLabels.shortDate(_date), onTap: _pickDate),
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: 'Número de factura (opcional)',
          field: AppTextField(controller: _number, hintText: 'Serie y número'),
        ),
        const SizedBox(height: 22),
        const SectionHeader(title: 'Factura'),
        const SizedBox(height: 10),
        DraftPhotoGrid(
          photos: photos,
          addLabel: photos.isEmpty ? 'Fotografiar' : 'Otra hoja',
          onAdd: () => _invoice.take(context, ref, module: 'inventory', kind: 'invoice', title: 'Factura'),
        ),
        if (warehouses.length > 1) ...[
          const SizedBox(height: 22),
          const SectionHeader(title: 'Bodega donde se guarda'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final w in warehouses)
                ChoiceChip(
                  label: Text(w.name),
                  selected: selected == w.id,
                  onSelected: (_) => setState(() => _warehouse = w.id),
                ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        LabeledField(
          label: 'Notas (opcional)',
          field: AppTextField(controller: _note, hintText: 'Garantía, medidas, quién compró…', maxLines: 3),
        ),
      ],
    );
  }
}

/// Campo que abre un selector (fecha) con el aspecto de los de texto.
class PickerField extends StatelessWidget {
  const PickerField({super.key, required this.icon, required this.text, required this.onTap});

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: CustomColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CustomDimensions.radiusField),
      side: BorderSide(color: CustomColors.borderField),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CustomDimensions.radiusField),
      child: SizedBox(
        height: CustomDimensions.fieldHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(text, style: CustomTypography.verdana(fontSize: 15, color: CustomColors.primary)),
              ),
              Icon(icon, size: 18, color: CustomColors.tealMuted),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Precio escrito con coma o punto; null si no es un número válido.
double? parsePrice(String text) {
  final v = double.tryParse(text.trim().replaceAll(',', '.'));
  return v == null || v < 0 || v > 9999999 ? null : v;
}

/// Un artículo de la compra: uno que ya existe o uno nuevo, con cantidad y
/// precio por unidad.
class _LineSheet extends StatefulWidget {
  const _LineSheet({required this.items, this.initial});

  final List<StockItem> items;
  final String? initial;

  @override
  State<_LineSheet> createState() => _LineSheetState();
}

class _LineSheetState extends State<_LineSheet> {
  final _name = TextEditingController();
  final _unit = TextEditingController(text: 'unidad');
  final _qty = TextEditingController();
  final _price = TextEditingController();
  var _category = InventoryCategory.linens;
  late StockItem? _item = widget.items.where((i) => i.id == widget.initial).firstOrNull;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name.text = _item?.name ?? '';
    _category = _item?.category ?? _category;
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  void _pick(StockItem i) => setState(() {
    _item = i;
    _name.text = i.name;
    _category = i.category;
  });

  void _add() {
    final name = _name.text.trim();
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    final price = parsePrice(_price.text);
    // Escribir el nombre exacto de uno que ya existe no crea un duplicado.
    final item = _item ?? widget.items.where((i) => i.name.toLowerCase() == name.toLowerCase()).firstOrNull;
    final error = name.isEmpty
        ? 'Escribe el nombre.'
        : qty <= 0 || qty > 99999
        ? 'Escribe cuántos compraste.'
        : price == null
        ? 'Escribe el precio de cada uno.'
        : item == null && _unit.text.trim().isEmpty
        ? 'Escribe la unidad.'
        : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(
      PurchaseDraftLine(
        itemId: item?.id,
        name: item?.name ?? name,
        category: item?.category ?? _category,
        unit: item?.unit ?? _unit.text.trim(),
        qty: qty,
        unitCost: price!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _name.text.trim().toLowerCase();
    final matches = _item != null
        ? const <StockItem>[]
        : widget.items
              .where((i) => q.isEmpty ? i.category == InventoryCategory.linens : i.name.toLowerCase().contains(q))
              .take(6)
              .toList();
    return SheetScaffold(
      title: 'Agregar artículo',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledField(
              label: 'Nombre',
              field: AppTextField(
                controller: _name,
                hintText: 'Sábana queen, toalla de baño…',
                onChanged: (_) => setState(() => _item = null),
              ),
            ),
            if (matches.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('Ya en el inventario', style: CustomTypography.bodySmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [for (final i in matches) ActionChip(label: Text(i.name), onPressed: () => _pick(i))],
              ),
            ],
            if (_item == null) ...[
              const SizedBox(height: 14),
              Text('TIPO', style: CustomTypography.label),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final c in InventoryCategory.values)
                    ChoiceChip(
                      label: Text(c.label),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              LabeledField(
                label: 'Se cuenta por',
                field: AppTextField(controller: _unit, hintText: 'unidad, juego, par…'),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: LabeledField(
                    label: 'Cantidad',
                    field: AppTextField(controller: _qty, hintText: '0', keyboardType: TextInputType.number),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: LabeledField(
                    label: 'Precio c/u',
                    field: AppTextField(
                      controller: _price,
                      hintText: '0.00',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: CustomTypography.bodySmall.copyWith(color: CustomColors.error)),
            ],
            const SizedBox(height: 18),
            PrimaryButton(label: 'Agregar a la compra', onPressed: _add),
          ],
        ),
      ),
    );
  }
}
