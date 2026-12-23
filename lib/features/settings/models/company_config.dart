import 'package:argos_app/core/sound/notice_sound.dart';
import 'package:design_system/design_system.dart';

/// Lo que se configura de la empresa desde la app (`/tenants/{id}/settings`,
/// fase08.md §2).
class CompanyConfig {
  const CompanyConfig({
    required this.name,
    required this.checkinTime,
    required this.checkoutTime,
    required this.checkoutAlarmMinutes,
    required this.lateGraceMinutes,
    required this.breakfastMinutes,
    required this.lunchMinutes,
    required this.guestInstructions,
    required this.sound,
    required this.personalSound,
    this.brand,
  });

  factory CompanyConfig.fromJson(Map<String, dynamic> json) => CompanyConfig(
    name: '${json['name'] ?? ''}',
    checkinTime: '${json['checkin_time'] ?? '15:00'}',
    checkoutTime: '${json['checkout_time'] ?? '11:00'}',
    checkoutAlarmMinutes: (json['checkout_alarm_minutes'] as num?)?.toInt() ?? 30,
    lateGraceMinutes: (json['late_grace_minutes'] as num?)?.toInt() ?? 10,
    breakfastMinutes: (json['breakfast_minutes'] as num?)?.toInt() ?? 30,
    lunchMinutes: (json['lunch_minutes'] as num?)?.toInt() ?? 30,
    guestInstructions: '${json['guest_instructions'] ?? ''}',
    sound: NoticeSound.of(json['notification_sound'] as String?),
    personalSound: json['notification_sound_personal'] == true,
    brand: BrandPalette.fromJson(json['brand']),
  );

  final String name;

  /// `HH:MM`.
  final String checkinTime;
  final String checkoutTime;

  /// Minutos antes de la salida en que avisa la alarma de check-out.
  final int checkoutAlarmMinutes;

  /// Minutos de tolerancia antes de contar una llegada tarde.
  final int lateGraceMinutes;

  /// Minutos de desayuno y de almuerzo del personal; 0 = no se marcan.
  final int breakfastMinutes;
  final int lunchMinutes;
  final String guestInstructions;
  final NoticeSound sound;

  /// Cada persona puede elegir otro sonido.
  final bool personalSound;

  /// null = los colores de ARGOS.
  final BrandPalette? brand;
}

/// Sonido de los avisos de quien tiene la sesión (`/notifications/sound`).
class MySound {
  const MySound({required this.active, required this.company, required this.allowed, this.personal});

  factory MySound.fromJson(Map<String, dynamic> json) => MySound(
    active: NoticeSound.of(json['sound'] as String?),
    company: NoticeSound.of(json['company_sound'] as String?),
    personal: json['personal_sound'] == null ? null : NoticeSound.of(json['personal_sound'] as String?),
    allowed: json['personal_allowed'] == true,
  );

  final NoticeSound active;
  final NoticeSound company;

  /// null = el de la empresa.
  final NoticeSound? personal;
  final bool allowed;
}

/// Rol de la empresa con sus permisos (`/tenants/{id}/roles`).
class CompanyRole {
  const CompanyRole({
    required this.id,
    required this.key,
    required this.name,
    required this.isSystem,
    required this.scoped,
    required this.members,
    required this.permissions,
    required this.editable,
    required this.customized,
    this.description,
  });

  factory CompanyRole.fromJson(Map<String, dynamic> json) => CompanyRole(
    id: '${json['id']}',
    key: '${json['key']}',
    name: '${json['name']}',
    description: json['description'] as String?,
    isSystem: json['is_system'] == true,
    scoped: json['scoped'] == true,
    members: (json['members'] as num?)?.toInt() ?? 0,
    permissions: {for (final p in json['permissions'] as List? ?? const []) '$p'},
    editable: json['editable'] != false,
    customized: json['customized'] == true,
  );

  final String id;
  final String key;
  final String name;
  final String? description;
  final bool isSystem;

  /// Solo ve sus propiedades asignadas o propias.
  final bool scoped;
  final int members;
  final Set<String> permissions;

  /// Todos menos Administrador, que siempre tiene todo.
  final bool editable;

  /// Rol del sistema cuyos permisos ajustó la empresa.
  final bool customized;

  bool get isAdmin => key == 'admin';
  bool get isGuest => key == 'guest';
}
