import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/auth/models/session.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/inventory/data/inventory_repository.dart';
import 'package:argos_app/features/inventory/data/linens_repository.dart';
import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Permisos de inventario y moneda de la sesión.
class InventoryAccess {
  const InventoryAccess({required this.manage, required this.costs, required this.discard, required this.currency});

  factory InventoryAccess.of(WidgetRef ref) {
    final auth = ref.watch(sessionControllerProvider);
    final Session? session = auth is AuthSignedIn ? auth.session : null;
    bool can(String p) => session?.permissions.contains(p) ?? false;
    return InventoryAccess(
      manage: can('inventory.manage'),
      costs: can('inventory.costs'),
      discard: can('inventory.manage') || can('inventory.reconcile'),
      currency: session?.tenant.currency ?? 'GTQ',
    );
  }

  final bool manage;

  /// Ver y registrar precio, factura, fecha y lugar de compra.
  final bool costs;
  final bool discard;
  final String currency;
}

/// Tras un movimiento o una compra: todo lo que muestra existencias.
void refreshInventory(WidgetRef ref) => ref
  ..invalidate(linensProvider)
  ..invalidate(laundryProvider)
  ..invalidate(purchasesProvider)
  ..invalidate(myInventoryProvider);

String inventoryError(Object e) =>
    e is DioException ? 'Necesitas conexión para usar esta parte del inventario.' : errorMessage(e);

/// Lista con sus estados de carga y error; [builder] arma el contenido.
class InventoryAsyncList<T> extends StatelessWidget {
  const InventoryAsyncList({super.key, required this.value, required this.onRefresh, required this.builder});

  final AsyncValue<T> value;
  final Future<void> Function() onRefresh;
  final List<Widget> Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    final data = value.valueOrNull;
    final List<Widget> children;
    if (data != null) {
      children = builder(data);
    } else if (value.isLoading) {
      children = [
        for (var i = 0; i < 4; i++) ...[
          const Skeleton(width: double.infinity, height: 72, radius: CustomDimensions.radiusCard),
          const SizedBox(height: 10),
        ],
      ];
    } else {
      children = [ErrorState(message: inventoryError(value.error ?? 'Error'), onRetry: onRefresh)];
    }
    return RefreshIndicator(
      color: CustomColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: children,
      ),
    );
  }
}
