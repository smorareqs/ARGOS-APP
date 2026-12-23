import 'package:design_system/tokens/brand_palette.dart';
import 'package:flutter/material.dart';

/// Paleta de color ARGOS — Teal profundo como base, dorado como acento de acción.
/// Ref: ARGOS Design System · 01 · Paleta de color.
///
/// Los colores de marca salen de la empresa activa ([applyBrand]): por eso son
/// getters y no se usan dentro de expresiones `const`. Los de estado (éxito,
/// aviso, error) significan lo mismo en todas las empresas y siguen fijos.
abstract final class CustomColors {
  static BrandTokens _t = BrandTokens.argos;

  /// Colores de la empresa que se están usando; null = los de ARGOS.
  static BrandPalette? get brand => _t.palette;

  /// Cambia los colores de marca de toda la app. Con null vuelve a ARGOS.
  /// Devuelve si algo cambió (hay que redibujar la app entera).
  static bool applyBrand(BrandPalette? palette) {
    if (palette == _t.palette) return false;
    _t = palette == null ? BrandTokens.argos : BrandTokens.from(palette);
    return true;
  }

  // ── Marca ───────────────────────────────────────────────
  /// Teal profundo · color primario de marca. Fondos, texto, navegación.
  static Color get primary => _t.primary;

  /// Dorado Peru · acento. Indicadores, métricas, estados activos.
  static Color get secondary => _t.accent;

  /// Botón principal (con texto blanco) y enlaces.
  static Color get action => _t.action;

  // ── Tonos de apoyo ─────────────────────────────────────
  /// Teal secundario.
  static Color get tealMuted => _t.tealMuted;

  /// Verde · estado "en vivo" / operativo.
  static const Color success = Color(0xFF5A8A6B);

  /// Rojo · incidencia / error.
  static const Color error = Color(0xFF892F26);

  /// Teal lavado · superficies de mapa.
  static Color get tealWashed => _t.tealWashed;

  // ── Neutros cálidos (arena) ────────────────────────────
  /// Lienzo / fondo base.
  static Color get canvas => _t.canvas;

  /// Fondo de app.
  static Color get background => _t.background;

  /// Superficie suave.
  static Color get surfaceSoft => _t.surfaceSoft;

  /// Tarjeta / superficie elevada.
  static const Color surface = Color(0xFFFFFFFF);

  // ── Texto ──────────────────────────────────────────────
  /// Texto principal (= primary).
  static Color get textPrimary => _t.primary;

  /// Texto de cuerpo.
  static Color get textBody => _t.textBody;

  /// Texto secundario.
  static Color get textSecondary => _t.textSecondary;

  /// Texto tenue / etiqueta.
  static Color get textMuted => _t.textMuted;

  // ── Bordes y divisores ─────────────────────────────────
  /// Borde de campo (inputs).
  static Color get borderField => _t.borderField;

  /// Borde de tarjeta.
  static Color get border => _t.border;

  /// Divisor sutil.
  static Color get divider => _t.divider;

  /// Pista / track (sliders, barras).
  static Color get track => _t.track;

  // ── Sobre color ────────────────────────────────────────
  /// Texto/iconos sobre [primary].
  static const Color onPrimary = Color(0xFFFFFFFF);

  /// Texto/iconos sobre [secondary].
  static const Color onSecondary = Color(0xFFFFFFFF);

  /// Texto sobre superficies claras.
  static Color get onSurface => _t.primary;

  /// Texto sobre fondo (alias de [textPrimary]).
  static Color get onBackground => _t.primary;

  /// Color de elementos deshabilitados.
  static const Color disabled = Color(0xFFB0B0A6);

  // ── Estados (insignias, avisos) ────────────────────────
  // Ref: ux-ui.md §2.2 · tokens nuevos compartidos con la web.

  /// Texto y borde de advertencia (retraso, vencido, pendiente de acuse).
  static const Color warning = Color(0xFF9A6722);

  /// Fondo de insignia de advertencia.
  static const Color warningSoft = Color(0xFFF6E7D2);

  /// Fondo de insignia de éxito.
  static const Color successSoft = Color(0xFFE3EEE6);

  /// Fondo de insignia de error.
  static const Color errorSoft = Color(0xFFF3E1DE);

  /// Fondo de insignia informativa (= [tealWashed]).
  static Color get infoSoft => _t.tealWashed;

  /// Fondo de insignia neutra (= [track]).
  static Color get neutralSoft => _t.track;

  /// Scrim de modales y hojas · rgba(0,56,65,0.55).
  static Color get overlay => _t.overlay;

  /// Barra de estado "sin conexión".
  static const Color offline = Color(0xFF5A5A52);

  // ── Error sobre teal (login y desbloqueo) ──────────────
  /// Texto de error sobre [primary].
  static const Color errorOnDark = Color(0xFFE3A99A);

  /// Borde de campo con error sobre [primary].
  static const Color errorBorderOnDark = Color(0xFFC97A6E);
}
