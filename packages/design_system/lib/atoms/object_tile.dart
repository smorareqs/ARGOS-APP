import 'package:design_system/tokens/custom_dimensions.dart';
import 'package:design_system/tokens/custom_tints.dart';
import 'package:design_system/tokens/custom_typography.dart';
import 'package:flutter/material.dart';

/// Mosaico con volumen: el objeto de una categoría (tipo de tarea, activo,
/// artículo) sobre su fondo de color, con luz arriba y sombra del mismo tono.
/// Es la versión móvil de los íconos con volumen (`app-dim-icon`) de la web.
class ObjectTile extends StatelessWidget {
  const ObjectTile({
    super.key,
    required this.icon,
    required this.tint,
    this.size = 44,
  });

  final IconData icon;
  final Tint tint;

  /// Lado del mosaico; el ícono ocupa la mitad.
  final double size;

  @override
  Widget build(BuildContext context) {
    final top = Color.lerp(tint.bg, Colors.white, 0.55)!;
    final bottom = Color.lerp(tint.bg, tint.ink, 0.10)!;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.3),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [top, bottom],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
          boxShadow: [
            BoxShadow(
              color: tint.ink.withValues(alpha: 0.18),
              blurRadius: size * 0.22,
              offset: Offset(0, size * 0.1),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            icon,
            size: size * 0.5,
            color: tint.ink,
            shadows: [
              Shadow(
                color: tint.ink.withValues(alpha: 0.25),
                blurRadius: 3,
                offset: const Offset(0, 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Etiqueta pequeña con el tinte de su categoría (p. ej. "Salida").
class TintLabel extends StatelessWidget {
  const TintLabel({super.key, required this.label, required this.tint});

  final String label;
  final Tint tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint.bg,
        borderRadius: BorderRadius.circular(CustomDimensions.radiusPill),
      ),
      child: Text(
        label,
        style: CustomTypography.verdana(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: tint.ink,
        ),
      ),
    );
  }
}
