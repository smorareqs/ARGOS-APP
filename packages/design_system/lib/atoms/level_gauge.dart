import 'package:design_system/atoms/progress_bar.dart';
import 'package:design_system/tokens/custom_colors.dart';
import 'package:design_system/tokens/custom_typography.dart';
import 'package:flutter/material.dart';

/// Estado de una existencia frente a su mínimo.
enum StockLevel {
  ok('Bien', CustomColors.success, CustomColors.successSoft),
  low('Bajo mínimo', CustomColors.warning, CustomColors.warningSoft),
  out('Sin existencia', CustomColors.error, CustomColors.errorSoft);

  const StockLevel(this.label, this.color, this.soft);

  final String label;
  final Color color;
  final Color soft;

  /// `out` sin existencia, `low` en el mínimo o por debajo, `ok` arriba.
  static StockLevel of(double qty, double min) {
    if (qty <= 0) return StockLevel.out;
    if (min > 0 && qty <= min) return StockLevel.low;
    return StockLevel.ok;
  }
}

/// Nivel de una existencia contra su mínimo (como la lista de artículos de
/// Inventario en la web): barra coloreada por estado, marca del mínimo y
/// etiqueta del estado. La barra llena equivale a dos veces el mínimo.
class LevelGauge extends StatelessWidget {
  const LevelGauge({super.key, required this.qty, required this.min});

  final double qty;
  final double min;

  @override
  Widget build(BuildContext context) {
    final level = StockLevel.of(qty, min);
    final full = min > 0 ? min * 2 : (qty <= 0 ? 1.0 : qty);
    return Semantics(
      label: level.label,
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => Stack(
                clipBehavior: Clip.none,
                children: [
                  ProgressBar(
                    value: qty / full,
                    fillColor: level.color,
                    trackColor: level.soft,
                  ),
                  if (min > 0)
                    Positioned(
                      left: c.maxWidth / 2 - 1,
                      top: -2,
                      bottom: -2,
                      child: Container(width: 2, color: CustomColors.textMuted),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            level.label,
            style: CustomTypography.verdana(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: level.color,
            ),
          ),
        ],
      ),
    );
  }
}
