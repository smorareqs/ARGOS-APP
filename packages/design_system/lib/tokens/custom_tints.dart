import 'package:flutter/material.dart';

/// Par de color de un mosaico: fondo suave + tinta (ícono y texto).
@immutable
class Tint {
  const Tint(this.bg, this.ink);

  /// Fondo suave del mosaico o la etiqueta.
  final Color bg;

  /// Color del ícono y del texto sobre [bg].
  final Color ink;
}

/// Tintes de categoría compartidos con la web (`TYPE_META` y `CATEGORY_META`
/// de ARGOS-WEB, segunda vuelta visual 2026-11-24). Sirven para distinguir de
/// un vistazo el tipo de tarea o la categoría de un activo o artículo.
abstract final class CustomTints {
  /// Terracota · limpieza de salida, pintura.
  static const Tint clay = Tint(Color(0xFFFBE3D4), Color(0xFFA2481D));

  /// Salvia · limpieza profunda.
  static const Tint sage = Tint(Color(0xFFDCECE4), Color(0xFF2F6A52));

  /// Miel · repaso antes de llegada.
  static const Tint honey = Tint(Color(0xFFFCEFD0), Color(0xFF8A5A1A));

  /// Cielo · inspección.
  static const Tint sky = Tint(Color(0xFFDBEAF0), Color(0xFF2C6378));

  /// Rosa óxido · mantenimiento, incidencias, otros.
  static const Tint rust = Tint(Color(0xFFF6DCD8), Color(0xFF892F26));

  /// Teal lavado · elevadores, plomería.
  static const Tint teal = Tint(Color(0xFFE2EDEF), Color(0xFF2C5C64));

  /// Pizarra · cámaras.
  static const Tint slate = Tint(Color(0xFFE8EDF0), Color(0xFF3D5560));

  /// Agua · bombas, aire acondicionado.
  static const Tint aqua = Tint(Color(0xFFDCF0F4), Color(0xFF22677A));

  /// Piedra · electrodomésticos.
  static const Tint stone = Tint(Color(0xFFECEEEA), Color(0xFF4E5E5C));

  /// Ámbar · electricidad, mobiliario.
  static const Tint amber = Tint(Color(0xFFFBECD9), Color(0xFF93561A));

  /// Trigo · hotelería, blancos.
  static const Tint wheat = Tint(Color(0xFFF4EAD0), Color(0xFF74560F));
}
