import 'package:argos_app/core/utils/date_labels.dart';
import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/hospitality/models/reservation.dart' show money;
import 'package:argos_app/features/inventory/data/linens_repository.dart';
import 'package:argos_app/features/inventory/models/linens.dart';
import 'package:argos_app/features/inventory/presentation/pages/purchase_pages.dart';
import 'package:argos_app/features/inventory/presentation/widgets/inventory_access.dart';
import 'package:argos_app/features/inventory/presentation/widgets/linens_tab.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Un blanco: dónde están sus piezas, cuánto costó y sus compras.
class LinenDetailPage extends ConsumerWidget {
  const LinenDetailPage({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = InventoryAccess.of(ref);
    final async = ref.watch(linensProvider);
    final l = async.valueOrNull?.where((l) => l.itemId == itemId).firstOrNull;
    if (l == null) {
      return FormScaffold(
        title: 'Blancos',
        onBack: () => context.pop(),
        children: [
          if (async.isLoading)
            const Skeleton(width: double.infinity, height: 160, radius: CustomDimensions.radiusCard)
          else
            ErrorState(
              message: async.hasError ? inventoryError(async.error!) : 'No encontramos este artículo.',
              onRetry: () => ref.invalidate(linensProvider),
            ),
        ],
      );
    }
    final purchases = access.costs
        ? (ref.watch(purchasesProvider).valueOrNull ?? const <Purchase>[])
              .where((p) => p.items.any((i) => i.itemId == itemId))
              .toList()
        : const <Purchase>[];
    return DetailScaffold(
      overline: 'Blancos',
      title: l.name,
      subtitle: '${formatQty(l.available)} disponibles de ${formatQty(l.total)}',
      status: l.isLow ? const StatusBadge(label: 'Quedan pocos', variant: StatusBadgeVariant.incident) : null,
      onBack: () => context.pop(),
      footer: access.costs
          ? PrimaryButton(
              label: 'Registrar compra',
              onPressed: () => context.push('/inventory/purchases/new?item=$itemId'),
            )
          : null,
      children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Dónde están', style: CustomTypography.cardTitle),
              const SizedBox(height: 12),
              LinenStates(linen: l),
              if (l.min > 0) ...[
                const SizedBox(height: 12),
                Text('Avisar cuando queden menos de ${formatQty(l.min)}', style: CustomTypography.bodySmall),
              ],
            ],
          ),
        ),
        if (l.lastCost != null) ...[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Última compra', style: CustomTypography.cardTitle),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (l.lastSupplier != null) l.lastSupplier!,
                          if (l.lastDate != null) DateLabels.shortDate(l.lastDate!),
                        ].join(' · '),
                        style: CustomTypography.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${money(l.lastCost!, access.currency)} c/u',
                  style: CustomTypography.garamond(fontSize: 22, height: 1, color: CustomColors.primary),
                ),
              ],
            ),
          ),
        ],
        if (access.manage) ...[
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Editar nombre y mínimo',
            onPressed: () async {
              final done = await showArgosSheet<bool>(context, builder: (_) => _EditSheet(linen: l));
              if (done == true && context.mounted) {
                refreshInventory(ref);
                showToast(context, 'Cambios guardados.');
              }
            },
          ),
        ],
        if (purchases.isNotEmpty) ...[
          const SizedBox(height: 24),
          const SectionHeader(title: 'Compras'),
          const SizedBox(height: 10),
          PurchaseList(purchases: purchases, currency: access.currency),
        ],
      ],
    );
  }
}

class _EditSheet extends ConsumerStatefulWidget {
  const _EditSheet({required this.linen});

  final Linen linen;

  @override
  ConsumerState<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends ConsumerState<_EditSheet> {
  late final _name = TextEditingController(text: widget.linen.name);
  late final _unit = TextEditingController(text: widget.linen.unit);
  late int _min = widget.linen.min.round();
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _unit.text.trim().isEmpty) {
      showToast(context, 'Escribe el nombre y la unidad.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(linensRepositoryProvider)
          .updateItem(widget.linen.itemId, name: _name.text.trim(), unit: _unit.text.trim(), min: _min);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) showToast(context, inventoryError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
    title: 'Editar blanco',
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledField(label: 'Nombre', field: AppTextField(controller: _name)),
          const SizedBox(height: 14),
          LabeledField(label: 'Se cuenta por', field: AppTextField(controller: _unit)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text('Avisar cuando queden menos de', style: CustomTypography.body)),
              const SizedBox(width: 12),
              NumberStepper(
                value: _min,
                max: 9999,
                semanticLabel: 'Mínimo en bodega',
                onChanged: (v) => setState(() => _min = v),
              ),
            ],
          ),
          const SizedBox(height: 18),
          PrimaryButton(label: 'Guardar', isLoading: _saving, onPressed: _saving ? null : _save),
        ],
      ),
    ),
  );
}
