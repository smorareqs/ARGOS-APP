import 'package:argos_app/core/utils/toast.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cargando o error de una pantalla de configuración; [data] cuando ya hay
/// algo que mostrar.
class SettingsLoad<T> extends StatelessWidget {
  const SettingsLoad({super.key, required this.value, required this.onRetry, required this.data});

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T value) data;

  @override
  Widget build(BuildContext context) {
    final loaded = value.valueOrNull;
    if (loaded != null) return data(loaded);
    if (value.hasError) return ErrorState(message: errorMessage(value.error!), onRetry: onRetry);
    return Column(
      children: [
        for (var i = 0; i < 4; i++) ...[
          const Skeleton(width: double.infinity, height: 84, radius: CustomDimensions.radiusCard),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
