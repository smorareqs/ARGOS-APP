import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';

/// Usuario autenticado.
class SessionUser {
  const SessionUser({
    required this.id,
    required this.email,
    required this.fullName,
    this.totpEnabled = false,
  });

  final String id;
  final String email;
  final String fullName;
  final bool totpEnabled;

  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;
}

/// Empresa (tenant) activa en la sesión.
class ActiveTenant {
  const ActiveTenant({
    required this.id,
    required this.name,
    this.logoUrl,
    this.timezone = 'America/Guatemala',
    this.currency = 'GTQ',
    this.features = const {},
    this.readOnly = false,
    this.billingStatus = 'active',
    this.brand,
    this.wordmarkUrl,
    this.sound = 'argos',
  });

  final String id;
  final String name;
  final String? logoUrl;
  final String timezone;
  final String currency;

  /// Banderas del tenant: `reservations`, `parking`, `shared_areas`…
  final Map<String, bool> features;

  bool hasFeature(String key) => features[key] ?? false;

  /// Pago vencido de más días: la empresa solo puede leer (402 al escribir).
  final bool readOnly;

  /// `trialing`, `active`, `past_due`, `suspended` o `cancelled`.
  final String billingStatus;

  bool get pastDue => billingStatus == 'past_due';

  /// Colores de la empresa; null = los de ARGOS.
  final BrandPalette? brand;

  /// Logo horizontal. Es una URL firmada que vence: si no carga, se muestra
  /// el nombre.
  final String? wordmarkUrl;

  /// Sonido de los avisos ya resuelto para esta persona (`NoticeSound`).
  final String sound;
}

/// Membresía del usuario en una empresa, con su rol.
class Membership {
  const Membership({
    required this.tenantId,
    required this.tenantName,
    required this.roleKey,
    required this.roleName,
    this.tenantLogoUrl,
  });

  final String tenantId;
  final String tenantName;
  final String? tenantLogoUrl;
  final String roleKey;
  final String roleName;
}

/// Sesión completa: quién es el usuario, en qué empresa opera, con qué rol y
/// permisos. Es lo que decide qué pantallas existen (PRD 3).
class Session {
  const Session({
    required this.user,
    required this.tenant,
    required this.roleKey,
    required this.roleName,
    required this.permissions,
    this.memberships = const [],
  });

  final SessionUser user;
  final ActiveTenant tenant;
  final String roleKey;
  final String roleName;
  final Set<String> permissions;

  /// Membresías activas del usuario (incluida la actual).
  final List<Membership> memberships;

  bool can(String permission) => permissions.contains(permission);

  /// Si [other] da lo mismo en pantalla. Las URL de los logos no cuentan:
  /// se firman de nuevo en cada respuesta.
  bool sameAs(Session other) =>
      user.id == other.user.id &&
      user.fullName == other.user.fullName &&
      user.totpEnabled == other.user.totpEnabled &&
      tenant.id == other.tenant.id &&
      tenant.name == other.tenant.name &&
      tenant.brand == other.tenant.brand &&
      tenant.sound == other.tenant.sound &&
      tenant.timezone == other.tenant.timezone &&
      tenant.currency == other.tenant.currency &&
      tenant.readOnly == other.tenant.readOnly &&
      tenant.billingStatus == other.tenant.billingStatus &&
      (tenant.logoUrl == null) == (other.tenant.logoUrl == null) &&
      (tenant.wordmarkUrl == null) == (other.tenant.wordmarkUrl == null) &&
      mapEquals(tenant.features, other.tenant.features) &&
      roleKey == other.roleKey &&
      roleName == other.roleName &&
      setEquals(permissions, other.permissions) &&
      memberships.length == other.memberships.length;

  bool get hasOtherTenants => memberships.any((m) => m.tenantId != tenant.id);
}

/// Sesión leída de la caché local y cuándo se guardó.
class CachedSession {
  const CachedSession(this.session, this.savedAt);

  final Session session;
  final DateTime savedAt;
}
