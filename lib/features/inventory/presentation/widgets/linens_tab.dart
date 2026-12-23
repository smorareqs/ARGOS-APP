import 'package:argos_app/core/utils/date_labels.dart';
import 'package:argos_app/features/hospitality/models/reservation.dart' show money;
import 'package:argos_app/features/inventory/data/linens_repository.dart';
import 'package:argos_app/features/inventory/models/linens.dart';
import 'package:argos_app/features/inventory/models/my_inventory.dart';
import 'package:argos_app/features/inventory/presentation/pages/inventory_page.dart';
import 'package:argos_app/features/inventory/presentation/widgets/inventory_access.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Inventario · Blancos: cuántos hay disponibles, en custodia, sucios y en
/// lavandería, con su precio y última compra para quien tiene ese permiso.
class LinensTab extends ConsumerWidget {
  const LinensTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = InventoryAccess.of(ref);
    return InventoryAsyncList(
      value: ref.watch(linensProvider),
      onRefresh: () => ref.refresh(linensProvider.future).then((_) {}, onError: (_) {}),
      builder: (linens) => [
        if (access.costs) ...[
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: 'Nueva compra',
                  onPressed: () => context.push('/inventory/purchases/new'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SecondaryButton(label: 'Ver compras', onPressed: () => context.push('/inventory/purchases')),
              ),
            ],
          ),
          const SizedBox(height: 20),
        ],
        if (linens.isEmpty)
          EmptyState(
            icon: Icons.dry_cleaning_outlined,
            title: 'Aún no hay blancos',
            message: access.costs
                ? 'Registra una compra de sábanas o toallas y aparecerán aquí.'
                : 'Cuando se registren sábanas o toallas las verás aquí.',
          )
        else
          for (final l in linens) ...[
            _LinenCard(linen: l, currency: access.currency, onTap: () => context.push('/inventory/linens/${l.itemId}')),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _LinenCard extends StatelessWidget {
  const _LinenCard({required this.linen, required this.currency, required this.onTap});

  final Linen linen;
  final String currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = linen;
    return AppCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              inventoryCategoryTile(InventoryCategory.linens),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.name, style: CustomTypography.cardTitle),
                    if (l.lastCost != null)
                      Text(
                        [
                          '${money(l.lastCost!, currency)} c/u',
                          if (l.lastSupplier != null) l.lastSupplier!,
                          if (l.lastDate != null) DateLabels.shortDate(l.lastDate!),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CustomTypography.bodySmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatQty(l.available),
                    style: CustomTypography.garamond(
                      fontSize: 26,
                      height: 1,
                      color: l.isLow ? CustomColors.error : CustomColors.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(l.isLow ? 'quedan pocos' : 'disponibles', style: CustomTypography.bodySmall.copyWith(fontSize: 11)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          LinenStates(linen: l),
        ],
      ),
    );
  }
}

/// Barra con la parte limpia, en custodia, sucia y en lavandería de un blanco.
class LinenStates extends StatelessWidget {
  const LinenStates({super.key, required this.linen});

  final Linen linen;

  @override
  Widget build(BuildContext context) {
    final states = [
      ('Limpios', linen.available, CustomColors.success),
      ('En custodia', linen.custody, CustomColors.tealMuted),
      ('Sucios', linen.dirty, CustomTints.clay.ink),
      ('Lavandería', linen.washing, CustomTints.aqua.ink),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 6,
            child: linen.total <= 0
                ? ColoredBox(color: CustomColors.track, child: const SizedBox.expand())
                : Row(
                    children: [
                      for (final (_, qty, color) in states)
                        if (qty > 0) Expanded(flex: (qty * 100).round(), child: ColoredBox(color: color, child: const SizedBox.expand())),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final (label, qty, color) in states)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text('$label ${formatQty(qty)}', style: CustomTypography.bodySmall.copyWith(fontSize: 12)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
