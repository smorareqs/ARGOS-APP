import 'package:design_system/tokens/custom_colors.dart';
import 'package:flutter/material.dart';

/// Tokens de elevación ARGOS.
/// Ref: ARGOS Design System · 03 · Sombra de elevación.
abstract final class CustomShadows {
  /// Elevación de tarjeta / superficie flotante.
  /// `0 8px 20px rgba(0,56,65,.10)`
  static List<BoxShadow> get card => [
    BoxShadow(
      color: CustomColors.primary.withValues(alpha: 0.10),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];

  /// Glow del CTA dorado. `0 8px 20px rgba(197,135,60,.28)`
  static List<BoxShadow> get cta => [
    BoxShadow(
      color: CustomColors.action.withValues(alpha: 0.28),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];
}
