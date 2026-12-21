import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Una propiedad del propietario (`GET /properties`, ya filtrado a las suyas).
class OwnedProperty {
  const OwnedProperty({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.isActive,
    required this.assigned,
    this.buildingName,
    this.address,
    this.zone,
    this.bedrooms,
    this.bathrooms,
    this.maxGuests,
  });

  factory OwnedProperty.fromJson(Map<String, dynamic> j) => OwnedProperty(
    id: '${j['id'] ?? ''}',
    code: '${j['code'] ?? ''}',
    name: '${j['name'] ?? ''}',
    type: '${j['type'] ?? 'other'}',
    isActive: j['is_active'] != false,
    buildingName: j['building_name'] as String?,
    address: j['address'] as String?,
    zone: (j['zone'] ?? j['building_zone']) as String?,
    bedrooms: (j['bedrooms'] as num?)?.toInt(),
    bathrooms: (j['bathrooms'] as num?)?.toInt(),
    maxGuests: (j['max_guests'] as num?)?.toInt(),
    assigned: [
      for (final a in j['assigned'] as List? ?? const [])
        if (a is Map && a['full_name'] != null) '${a['full_name']}',
    ],
  );

  final String id;
  final String code;
  final String name;
  final String type;
  final bool isActive;
  final String? buildingName;
  final String? address;
  final String? zone;
  final int? bedrooms;
  final int? bathrooms;
  final int? maxGuests;
  final List<String> assigned;

  String get typeLabel => switch (type) {
    'apartment' => 'Apartamento',
    'house' => 'Casa',
    'room' => 'Habitación',
    _ => 'Propiedad',
  };

  IconData get typeIcon => switch (type) {
    'apartment' => CustomIcons.properties,
    'house' => CustomIcons.property,
    'room' => Icons.bed_outlined,
    _ => CustomIcons.property,
  };

  Tint get tint => switch (type) {
    'apartment' => CustomTints.sky,
    'house' => CustomTints.sage,
    'room' => CustomTints.honey,
    _ => CustomTints.stone,
  };

  /// "Torre Olivo · Santa Ana"
  String get place => [?buildingName, ?zone].join(' · ');

  /// "3 hab · 2 baños · 6 huéspedes"
  String get capacity => [
    if (bedrooms != null) '$bedrooms hab',
    if (bathrooms != null) '$bathrooms ${bathrooms == 1 ? 'baño' : 'baños'}',
    if (maxGuests != null) '$maxGuests huéspedes',
  ].join(' · ');
}
