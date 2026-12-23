import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Los cuatro colores que elige cada empresa (fase01.md §3.7, "Marca de la
/// empresa"). Los demás tonos salen de ellos en [BrandTokens].
@immutable
class BrandPalette {
  const BrandPalette({
    required this.primary,
    required this.accent,
    required this.action,
    required this.background,
  });

  /// Colores de ARGOS en la app.
  static const argos = BrandPalette(
    primary: Color(0xFF003841),
    accent: Color(0xFFC5873C),
    action: Color(0xFFC5873C),
    background: Color(0xFFF4F1EA),
  );

  /// Lee `{primary, accent, action, background}` en `#RRGGBB`; null si falta
  /// alguno o no es un color.
  static BrandPalette? fromJson(Object? json) {
    if (json is! Map) return null;
    final p = parseHex('${json['primary']}');
    final a = parseHex('${json['accent']}');
    final c = parseHex('${json['action']}');
    final b = parseHex('${json['background']}');
    if (p == null || a == null || c == null || b == null) return null;
    return BrandPalette(primary: p, accent: a, action: c, background: b);
  }

  /// Títulos, texto fuerte, íconos y cabeceras.
  final Color primary;

  /// Indicadores, foco y gráficos; nunca texto.
  final Color accent;

  /// Botón principal (texto blanco) y enlaces.
  final Color action;

  /// Fondo de las pantallas.
  final Color background;

  Map<String, String> toJson() => {
    'primary': hexOf(primary),
    'accent': hexOf(accent),
    'action': hexOf(action),
    'background': hexOf(background),
  };

  /// `#RRGGBB` (con o sin `#`) a color, o null.
  static Color? parseHex(String value) {
    final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(value.trim());
    return m == null ? null : Color(0xFF000000 | int.parse(m[1]!, radix: 16));
  }

  static String hexOf(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// Contraste WCAG de un color con el blanco (1 a 21).
  static double contrastWithWhite(Color c) => 1.05 / (c.computeLuminance() + 0.05);

  @override
  bool operator ==(Object other) =>
      other is BrandPalette &&
      other.primary == primary &&
      other.accent == accent &&
      other.action == action &&
      other.background == background;

  @override
  int get hashCode => Object.hash(primary, accent, action, background);
}

/// Tonos derivados de la marca, con las mismas mezclas que la web
/// (`:root[data-brand]` en argos-tokens.css).
@immutable
class BrandTokens {
  const BrandTokens._({
    required this.palette,
    required this.primary,
    required this.accent,
    required this.action,
    required this.tealMuted,
    required this.tealWashed,
    required this.canvas,
    required this.background,
    required this.surfaceSoft,
    required this.textBody,
    required this.textSecondary,
    required this.textMuted,
    required this.borderField,
    required this.border,
    required this.divider,
    required this.track,
    required this.overlay,
  });

  /// Los de ARGOS, escritos a mano en el sistema de diseño.
  static const argos = BrandTokens._(
    palette: null,
    primary: Color(0xFF003841),
    accent: Color(0xFFC5873C),
    action: Color(0xFFC5873C),
    tealMuted: Color(0xFF3A6168),
    tealWashed: Color(0xFFE6EEEC),
    canvas: Color(0xFFE7E4DD),
    background: Color(0xFFF4F1EA),
    surfaceSoft: Color(0xFFFBFAF6),
    textBody: Color(0xFF5A5A52),
    textSecondary: Color(0xFF7D7D72),
    textMuted: Color(0xFF9A9A90),
    borderField: Color(0xFFE2DED3),
    border: Color(0xFFEDE9DE),
    divider: Color(0xFFF0ECE2),
    track: Color(0xFFEFEBE0),
    overlay: Color(0x8C003841),
  );

  factory BrandTokens.from(BrandPalette p) {
    const white = Color(0xFFFFFFFF);
    const black = Color(0xFF000000);
    return BrandTokens._(
      palette: p,
      primary: p.primary,
      accent: p.accent,
      action: p.action,
      tealMuted: mixOklab(p.primary, white, 0.80),
      tealWashed: mixOklab(p.primary, white, 0.09),
      canvas: mixOklab(p.background, black, 0.95),
      background: p.background,
      surfaceSoft: mixOklab(p.background, white, 0.40),
      textBody: mixOklab(const Color(0xFF5C5B58), p.primary, 0.88),
      textSecondary: mixOklab(const Color(0xFF7A7875), p.primary, 0.90),
      textMuted: mixOklab(const Color(0xFF9B9996), p.primary, 0.94),
      borderField: mixOklab(p.background, black, 0.91),
      border: mixOklab(p.background, black, 0.95),
      divider: mixOklab(p.background, black, 0.97),
      track: mixOklab(p.background, black, 0.97),
      overlay: p.primary.withValues(alpha: 0.55),
    );
  }

  final BrandPalette? palette;
  final Color primary;
  final Color accent;
  final Color action;
  final Color tealMuted;
  final Color tealWashed;
  final Color canvas;
  final Color background;
  final Color surfaceSoft;
  final Color textBody;
  final Color textSecondary;
  final Color textMuted;
  final Color borderField;
  final Color border;
  final Color divider;
  final Color track;
  final Color overlay;
}

/// `color-mix(in oklab, a weight, b)` de CSS: [weight] es la parte de [a].
Color mixOklab(Color a, Color b, double weight) {
  final x = _toOklab(a);
  final y = _toOklab(b);
  double m(double p, double q) => p * weight + q * (1 - weight);
  return _fromOklab(m(x.$1, y.$1), m(x.$2, y.$2), m(x.$3, y.$3));
}

(double, double, double) _toOklab(Color c) {
  double lin(double v) => v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  double cbrt(double v) => math.pow(v, 1 / 3).toDouble();
  final r = lin(c.r), g = lin(c.g), b = lin(c.b);
  final l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return (
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  );
}

Color _fromOklab(double lightness, double a, double b) {
  double cube(double v) => v * v * v;
  final l = cube(lightness + 0.3963377774 * a + 0.2158037573 * b);
  final m = cube(lightness - 0.1055613458 * a - 0.0638541728 * b);
  final s = cube(lightness - 0.0894841775 * a - 1.2914855480 * b);
  int channel(double v) {
    final g = v <= 0.0031308 ? 12.92 * v : 1.055 * math.pow(v, 1 / 2.4) - 0.055;
    return (g * 255).round().clamp(0, 255);
  }

  return Color.fromARGB(
    255,
    channel(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
    channel(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
    channel(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
  );
}
