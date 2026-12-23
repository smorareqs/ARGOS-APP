import 'package:argos_app/features/hospitality/models/hospitality.dart';

/// Un espacio de parqueo (`SpaceRead`).
class ParkingSpace {
  const ParkingSpace({
    required this.id,
    required this.code,
    required this.building,
    required this.level,
    required this.kind,
    required this.blocked,
  });

  factory ParkingSpace.fromJson(Map<String, dynamic> j) => ParkingSpace(
    id: '${j['id']}',
    code: '${j['code'] ?? ''}',
    building: '${j['building'] ?? ''}',
    level: '${j['level'] ?? ''}',
    kind: '${j['kind'] ?? 'guest'}',
    blocked: j['blocked'] == true,
  );

  final String id;
  final String code;
  final String building;
  final String level;

  /// `guest`, `visitor` o `staff`.
  final String kind;
  final bool blocked;

  String get place => [if (building.isNotEmpty) building, if (level.isNotEmpty) level].join(' · ');
}

/// Una estancia que todavía no tiene parqueo (`StayRead`).
class ParkingStay {
  const ParkingStay({
    required this.reservationCode,
    required this.guestName,
    required this.propertyCode,
    required this.building,
    required this.from,
    required this.to,
  });

  factory ParkingStay.fromJson(Map<String, dynamic> j) => ParkingStay(
    reservationCode: '${j['reservation_code'] ?? ''}',
    guestName: '${j['guest_name'] ?? ''}',
    propertyCode: '${j['property_code'] ?? ''}',
    building: '${j['building'] ?? ''}',
    from: '${j['from'] ?? ''}',
    to: '${j['to'] ?? ''}',
  );

  final String reservationCode;
  final String guestName;
  final String propertyCode;
  final String building;
  final String from;
  final String to;
}

/// Un espacio y quién lo tiene hoy.
class ParkingRow {
  const ParkingRow(this.space, this.taken);

  final ParkingSpace space;
  final ParkingSpot? taken;

  bool get free => taken == null && !space.blocked;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final plate = q.replaceAll(RegExp(r'[\s-]'), '');
    return space.code.toLowerCase().contains(q) ||
        (taken?.guestName.toLowerCase().contains(q) ?? false) ||
        (taken?.propertyCode.toLowerCase().contains(q) ?? false) ||
        (plate.isNotEmpty && (taken?.plate.toLowerCase().replaceAll('-', '').contains(plate) ?? false));
  }
}

/// Los espacios de hoy. La fecha de salida es exclusiva, pero ese día el carro
/// sigue ahí hasta que el huésped se va.
List<ParkingRow> parkingRows(List<ParkingSpace> spaces, List<ParkingSpot> assignments, DateTime today) {
  final day = dayKey(today);
  final now = {
    // Si uno sale hoy y otro entra hoy, manda el que entra.
    for (final a in [...assignments]..sort((x, y) => x.from.compareTo(y.from)))
      if (a.from.compareTo(day) <= 0 && a.to.compareTo(day) >= 0) '${a.building}|${a.spaceCode}': a,
  };
  return [for (final s in spaces) ParkingRow(s, now['${s.building}|${s.code}'])];
}
