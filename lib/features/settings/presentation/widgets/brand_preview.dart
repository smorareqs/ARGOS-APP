import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Una pantalla en miniatura con la paleta, antes de guardarla.
class BrandPreview extends StatelessWidget {
  const BrandPreview({super.key, required this.palette});

  /// null = ARGOS.
  final BrandPalette? palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final t = p == null ? BrandTokens.argos : BrandTokens.from(p);
    Text text(String value, double size, Color color, {bool bold = false}) => Text(
      value,
      style: CustomTypography.verdana(
        fontSize: size,
        fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        color: color,
      ),
    );

    return ExcludeSemantics(
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: t.background,
          borderRadius: BorderRadius.circular(CustomDimensions.radiusCard),
          border: Border.all(color: t.borderField),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: t.primary,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Hola, Ana',
                      style: CustomTypography.garamond(fontSize: 22, color: Colors.white),
                    ),
                  ),
                  Icon(CustomIcons.notifications, color: Colors.white, size: 20),
                  const SizedBox(width: 4),
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    text('Limpieza de salida', 14, t.primary, bold: true),
                    const SizedBox(height: 4),
                    text('Apartamento 302 · 11:00 a 12:30', 12, t.textSecondary),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Row(
                        children: [
                          Expanded(flex: 3, child: Container(height: 6, color: t.accent)),
                          Expanded(flex: 2, child: Container(height: 6, color: t.track)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: t.action,
                        borderRadius: BorderRadius.circular(CustomDimensions.radiusField),
                      ),
                      child: text('Empezar tarea', 13, Colors.white, bold: true),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
