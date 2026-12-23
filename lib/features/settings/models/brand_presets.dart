import 'package:design_system/design_system.dart';
import 'package:flutter/painting.dart';

/// Combinaciones listas. Todas cumplen lo que pide el servidor: el color
/// principal y el de los botones se leen con texto blanco, y el fondo es
/// claro.
class BrandPreset {
  const BrandPreset(this.name, this.palette);

  final String name;

  /// null = los colores de ARGOS.
  final BrandPalette? palette;
}

const brandPresets = [
  BrandPreset('ARGOS', null),
  // Manual de marca de Entre Arenas: Space Cadet, Weldon Blue y Silver Sand.
  BrandPreset(
    'Entre Arenas',
    BrandPalette(
      primary: Color(0xFF12304E),
      accent: Color(0xFF709AA4),
      action: Color(0xFF12304E),
      background: Color(0xFFF4F3F2),
    ),
  ),
  BrandPreset(
    'Mar',
    BrandPalette(
      primary: Color(0xFF0B3C5D),
      accent: Color(0xFF2FA4C7),
      action: Color(0xFF0B6E99),
      background: Color(0xFFF1F5F7),
    ),
  ),
  BrandPreset(
    'Bosque',
    BrandPalette(
      primary: Color(0xFF1F3D2F),
      accent: Color(0xFFC9A24B),
      action: Color(0xFF2F6B4A),
      background: Color(0xFFF3F4EE),
    ),
  ),
  BrandPreset(
    'Vino',
    BrandPalette(
      primary: Color(0xFF4A1A2C),
      accent: Color(0xFFD08C7A),
      action: Color(0xFF8C2F4B),
      background: Color(0xFFF7F2F1),
    ),
  ),
  BrandPreset(
    'Grafito',
    BrandPalette(
      primary: Color(0xFF2A2E35),
      accent: Color(0xFFE08A4F),
      action: Color(0xFFA84A1C),
      background: Color(0xFFF4F4F3),
    ),
  ),
];

/// Contraste mínimo del texto blanco sobre el color (WCAG AA).
const _minText = 4.5;

/// Un fondo más oscuro que esto no deja leer los textos grises.
const _maxBackground = 1.35;

/// Las cuatro partes de la paleta, en palabras.
enum BrandPart {
  primary('Principal', 'Títulos, íconos y cabeceras'),
  action('Botones', 'Botón principal y enlaces'),
  accent('Acento', 'Indicadores y gráficas'),
  background('Fondo', 'Detrás de todas las pantallas');

  const BrandPart(this.label, this.detail);

  final String label;
  final String detail;

  Color of(BrandPalette p) => switch (this) {
    primary => p.primary,
    action => p.action,
    accent => p.accent,
    background => p.background,
  };

  BrandPalette set(BrandPalette p, Color c) => BrandPalette(
    primary: this == primary ? c : p.primary,
    accent: this == accent ? c : p.accent,
    action: this == action ? c : p.action,
    background: this == background ? c : p.background,
  );

  /// Por qué el color no sirve en esta parte, o null si sirve. Son las reglas
  /// de `branding.go`.
  String? problem(Color c) {
    final contrast = BrandPalette.contrastWithWhite(c);
    return switch (this) {
      primary || action when contrast < _minText => 'Muy claro: el texto blanco encima no se leería.',
      background when contrast > _maxBackground => 'Muy oscuro: los textos no se leerían bien.',
      _ => null,
    };
  }
}
