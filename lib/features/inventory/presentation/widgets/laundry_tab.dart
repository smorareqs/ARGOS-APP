import 'package:argos_app/core/utils/date_labels.dart';
import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/inventory/data/inventory_repository.dart';
import 'package:argos_app/features/inventory/data/linens_repository.dart';
import 'package:argos_app/features/inventory/models/linens.dart';
import 'package:argos_app/features/inventory/models/my_inventory.dart';
import 'package:argos_app/features/inventory/presentation/pages/inventory_page.dart';
import 'package:argos_app/features/inventory/presentation/widgets/inventory_access.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Inventario · Sucios: qué hay por lavar y qué está en lavandería por
/// bodega, y los pasos para moverlo.
class LaundryTab extends ConsumerWidget {
  const LaundryTab({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, LaundryAction action, LaundryBoard board) async {
    // Marcar sucios necesita la custodia propia y las existencias.
    MyInventory? mine;
    if (action == LaundryAction.soiled) {
      try {
        mine = (await ref.read(myInventoryProvider.future)).$1;
      } on Object catch (e) {
        if (context.mounted) showToast(context, inventoryError(e));
        return;
      }
      if (!context.mounted) return;
    }
    final done = await showArgosSheet<bool>(
      context,
      builder: (_) => _LaundrySheet(action: action, board: board, mine: mine),
    );
    if (done == true && context.mounted) {
      showToast(context, action.done);
      refreshInventory(ref);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = InventoryAccess.of(ref);
    // Se mantiene cargado para abrir "Marcar sucios" sin espera.
    ref.watch(myInventoryProvider);
    return InventoryAsyncList(
      value: ref.watch(laundryProvider),
      onRefresh: () => ref.refresh(laundryProvider.future).then((_) {}, onError: (_) {}),
      builder: (board) {
        final byWarehouse = <String, List<LaundryRow>>{};
        for (final r in board.rows) {
          byWarehouse.putIfAbsent(r.warehouse, () => []).add(r);
        }
        return [
          Row(
            children: [
              Expanded(
                child: _Total(
                  value: board.dirty,
                  label: 'Por lavar',
                  icon: Icons.checkroom_outlined,
                  tint: CustomTints.clay,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Total(
                  value: board.washing,
                  label: 'En lavandería',
                  icon: Icons.local_laundry_service_outlined,
                  tint: CustomTints.aqua,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Marcar sucios', onPressed: () => _open(context, ref, LaundryAction.soiled, board)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'A lavandería',
                  onPressed: board.dirty > 0 ? () => _open(context, ref, LaundryAction.wash, board) : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SecondaryButton(
                  label: 'Recibir limpios',
                  onPressed: board.rows.isNotEmpty ? () => _open(context, ref, LaundryAction.clean, board) : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (board.rows.isEmpty)
            const EmptyState(
              icon: Icons.local_laundry_service_outlined,
              title: 'Todo está limpio',
              message: 'Aquí verás las sábanas y toallas usadas hasta que vuelvan limpias a la bodega.',
            ),
          for (final e in byWarehouse.entries) ...[
            Text(e.key, style: CustomTypography.sectionTitle),
            const SizedBox(height: 12),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, r) in e.value.indexed) ...[
                    if (i > 0) Divider(height: 1, color: CustomColors.divider),
                    _LaundryTile(row: r),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
          if (access.discard && board.rows.isNotEmpty)
            Center(
              child: TextButton(
                onPressed: () => _open(context, ref, LaundryAction.discard, board),
                child: const Text('Dar de baja por mancha o daño'),
              ),
            ),
          if (board.movements.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Últimos movimientos', style: CustomTypography.sectionTitle),
            const SizedBox(height: 12),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, m) in board.movements.take(15).indexed) ...[
                    if (i > 0) Divider(height: 1, color: CustomColors.divider),
                    AppListTile(
                      title: '${formatQty(m.qty)} × ${m.name}',
                      subtitle: [
                        m.label,
                        if (m.person != null) m.person!,
                        if (m.taskNumber != null) 'tarea #${m.taskNumber}',
                        DateLabels.relative(m.at),
                        if (m.note != null) m.note!,
                      ].join(' · '),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ];
      },
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.value, required this.label, required this.icon, required this.tint});

  final double value;
  final String label;
  final IconData icon;
  final Tint tint;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ObjectTile(icon: icon, tint: tint, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatQty(value), style: CustomTypography.garamond(fontSize: 26, height: 1, color: CustomColors.primary)),
                const SizedBox(height: 4),
                Text(label, style: CustomTypography.bodySmall.copyWith(fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LaundryTile extends StatelessWidget {
  const _LaundryTile({required this.row});

  final LaundryRow row;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          inventoryCategoryTile(row.category),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.name, style: CustomTypography.cardTitle),
                const SizedBox(height: 2),
                Text(
                  [
                    if (row.dirty > 0) '${formatQty(row.dirty)} por lavar',
                    if (row.washing > 0) '${formatQty(row.washing)} en lavandería',
                  ].join(' · '),
                  style: CustomTypography.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// De dónde salen las piezas: la fuente que espera el servidor y su nombre.
typedef _Source = ({String id, String label});

class _Option {
  const _Option(this.itemId, this.name, this.category, this.unit, this.max);

  final String itemId;
  final String name;
  final InventoryCategory category;
  final String unit;
  final int max;
}

/// Un paso del control de sucios: bodega, de dónde salen y cuántas piezas.
class _LaundrySheet extends ConsumerStatefulWidget {
  const _LaundrySheet({required this.action, required this.board, this.mine});

  final LaundryAction action;
  final LaundryBoard board;

  /// Solo para "Marcar sucios".
  final MyInventory? mine;

  @override
  ConsumerState<_LaundrySheet> createState() => _LaundrySheetState();
}

class _LaundrySheetState extends ConsumerState<_LaundrySheet> {
  late final List<_Source> _sources = switch (widget.action) {
    LaundryAction.soiled => const [(id: 'custody', label: 'Los que tengo yo'), (id: 'stock', label: 'De la bodega')],
    LaundryAction.wash => const [(id: 'dirty', label: 'Sucios')],
    _ => const [(id: 'washing', label: 'En lavandería'), (id: 'dirty', label: 'Sucios')],
  };
  late final Map<String, String> _warehouses = widget.mine != null
      ? {for (final w in widget.mine!.warehouses) w.id: w.name}
      : {for (final r in widget.board.rows) r.warehouseId: r.warehouse};

  // Abre donde haya algo que mover.
  late String _warehouse = _warehouses.keys.firstOrNull ?? '';
  late String _source = _sources.first.id;
  final _qty = <String, int>{};
  final _note = TextEditingController();
  var _saving = false;

  @override
  void initState() {
    super.initState();
    for (final s in _sources) {
      for (final w in _warehouses.keys) {
        if (_options(w, s.id).isNotEmpty) {
          _source = s.id;
          _warehouse = w;
          return;
        }
      }
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  List<_Option> _options(String warehouse, String source) {
    final mine = widget.mine;
    final all = mine == null
        ? [
            for (final r in widget.board.rows)
              if (r.warehouseId == warehouse)
                _Option(r.itemId, r.name, r.category, r.unit, (source == 'dirty' ? r.dirty : r.washing).floor()),
          ]
        : source == 'custody'
        ? [
            for (final c in mine.custody)
              if (c.washable) _Option(c.itemId, c.name, c.category, c.unit, c.qty.floor()),
          ]
        : [
            for (final i in mine.stockIn(warehouse))
              if (i.washable) _Option(i.id, i.name, i.category, i.unit, i.available.floor()),
          ];
    return all.where((o) => o.max > 0).toList();
  }

  Future<void> _save() async {
    if (widget.action == LaundryAction.discard && _note.text.trim().isEmpty) {
      showToast(context, 'Escribe el motivo de la baja.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(linensRepositoryProvider)
          .moveLaundry(widget.action, warehouseId: _warehouse, source: _source, items: _qty, note: _note.text);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) showToast(context, inventoryError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = _options(_warehouse, _source);
    final total = _qty.values.fold<int>(0, (a, b) => a + b);
    return SheetScaffold(
      title: widget.action.title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_sources.length > 1)
            Wrap(
              spacing: 8,
              children: [
                for (final s in _sources)
                  ChoiceChip(
                    label: Text(s.label),
                    selected: _source == s.id,
                    onSelected: (_) => setState(() {
                      _source = s.id;
                      _qty.clear();
                    }),
                  ),
              ],
            ),
          if (_warehouses.length > 1) ...[
            const SizedBox(height: 8),
            Text(
              widget.action == LaundryAction.soiled ? 'BODEGA DONDE QUEDAN' : 'BODEGA',
              style: CustomTypography.label,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final w in _warehouses.entries)
                  ChoiceChip(
                    label: Text(w.value),
                    selected: _warehouse == w.key,
                    onSelected: (_) => setState(() {
                      _warehouse = w.key;
                      _qty.clear();
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          if (options.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                _source == 'custody' ? 'No tienes blancos en custodia.' : 'No hay piezas aquí.',
                textAlign: TextAlign.center,
                style: CustomTypography.body,
              ),
            )
          else ...[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() {
                  for (final o in options) {
                    _qty[o.itemId] = o.max;
                  }
                }),
                child: const Text('Todos'),
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: options.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: CustomColors.divider),
                itemBuilder: (context, i) {
                  final o = options[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        inventoryCategoryTile(o.category, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(o.name, style: CustomTypography.cardTitle),
                              Text('Hay ${qtyWithUnit(o.max.toDouble(), o.unit)}', style: CustomTypography.bodySmall),
                            ],
                          ),
                        ),
                        NumberStepper(
                          value: _qty[o.itemId] ?? 0,
                          max: o.max,
                          semanticLabel: '${widget.action.title}: ${o.name}',
                          onChanged: (v) => setState(() => _qty[o.itemId] = v),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 12),
          AppTextField(
            controller: _note,
            hintText: widget.action == LaundryAction.discard ? 'Motivo: mancha, rotura…' : 'Nota (opcional)',
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: total == 0 ? widget.action.title : '${widget.action.title} · $total',
            isLoading: _saving,
            onPressed: total == 0 || _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}
