import 'package:argos_app/core/network/mock/mock_backend.dart';
import 'package:argos_app/core/realtime/realtime_client.dart';
import 'package:argos_app/features/settings/data/mock/mock_company.dart';

/// Rutas simuladas de configuración (fase08.md): colores, sonido, horarios,
/// roles y el sonido de cada persona. Revisan los permisos como el backend.
void registerSettingsMockRoutes(MockBackend backend) {
  final api = _MockSettingsApi(MockCompanies.of(backend));
  backend
    ..on('GET', '/tenants/{id}/settings', api.settings)
    ..on('PATCH', '/tenants/{id}/settings', api.save)
    ..on('GET', '/tenants/{id}/roles', api.roles)
    ..on('POST', '/tenants/{id}/roles', api.createRole)
    ..on('PATCH', '/tenants/{id}/roles/{role}', api.updateRole)
    ..on('DELETE', '/tenants/{id}/roles/{role}', api.deleteRole)
    ..on('POST', '/tenants/{id}/roles/{role}/reset', api.resetRole)
    ..on('GET', '/notifications/sound', api.sound)
    ..on('PUT', '/notifications/sound', api.setSound);
}

const _members = {
  'admin': 1,
  'supervisor': 1,
  'housekeeper': 1,
  'maintenance_lead': 1,
  'cleaner': 4,
  'maintenance': 2,
  'security': 2,
  'owner': 3,
};

class _MockSettingsApi {
  _MockSettingsApi(this._companies);

  final MockCompanies _companies;
  var _seq = 0;

  /// La empresa y los permisos de quien pide, o la respuesta de error.
  (MockCompany, Set<String>, MockCaller)? _enter(MockRequest req) {
    final who = _companies.whoIs(req);
    if (who == null) return null;
    final company = _companies.company(who.tenantId);
    return (company, company.role(who.roleKey).permissions, who);
  }

  static final _denied = MockResponse.problem(403, 'No tienes permiso para esta acción.');
  static final _noToken = MockResponse.problem(401, 'Token inválido o expirado.');

  void _changed() => mockRealtimeBus.add(const RealtimeMessage('session.changed'));

  Map<String, Object?> _settings(MockCompany c) => {
    'name': 'Costa Limpia S.A.',
    'legal_name': '',
    'nit': '',
    'logo_url': null,
    'wordmark_url': null,
    'brand': c.brand,
    'notification_sound': c.sound,
    'notification_sound_personal': c.personalSound,
    'timezone': 'America/Guatemala',
    'currency': 'GTQ',
    ...c.fields,
    'features': <String, bool>{},
  };

  MockResponse settings(MockRequest req) {
    final s = _enter(req);
    if (s == null) return _noToken;
    final (company, can, _) = s;
    if (!const ['tenant.settings', 'settings.appearance', 'settings.notifications'].any(can.contains)) {
      return _denied;
    }
    return MockResponse.json(_settings(company));
  }

  MockResponse save(MockRequest req) {
    final s = _enter(req);
    if (s == null) return _noToken;
    final (company, can, _) = s;
    final body = req.json;
    for (final key in body.keys) {
      final needs = switch (key) {
        'brand' || 'remove_brand' => 'settings.appearance',
        'notification_sound' || 'notification_sound_personal' => 'settings.notifications',
        _ => 'tenant.settings',
      };
      if (!can.contains(needs)) return _denied;
    }
    if (body['brand'] is Map) {
      company.brand = {for (final e in (body['brand'] as Map).entries) '${e.key}': '${e.value}'};
    }
    if (body['remove_brand'] == true) company.brand = null;
    if (body['notification_sound'] is String) company.sound = body['notification_sound'] as String;
    if (body['notification_sound_personal'] is bool) {
      company.personalSound = body['notification_sound_personal'] as bool;
    }
    for (final key in company.fields.keys.toList()) {
      if (body.containsKey(key)) company.fields[key] = body[key];
    }
    _changed();
    return MockResponse.json(_settings(company));
  }

  Map<String, Object?> _role(MockRole r) => {
    'id': r.id,
    'key': r.key,
    'name': r.name,
    'description': null,
    'is_system': r.isSystem,
    'scoped': r.scoped,
    'members': _members[r.key] ?? 0,
    'permissions': r.permissions.toList(),
    'editable': r.key != 'admin',
    'customized': r.customized,
  };

  MockResponse roles(MockRequest req) {
    final s = _enter(req);
    if (s == null) return _noToken;
    final (company, can, _) = s;
    if (!can.contains('users.read') && !can.contains('roles.manage')) return _denied;
    return MockResponse.json({
      'items': [for (final r in company.roles) _role(r)],
      'next_cursor': null,
    });
  }

  /// Nadie da (ni quita) permisos que no tiene, salvo los de lo propio.
  MockResponse? _check(Set<String> can, Set<String> before, Set<String> after) {
    if (after.isEmpty) return MockResponse.problem(422, 'Elige al menos un permiso para el rol.');
    final added = after.difference(before).where((p) => !p.endsWith('.own') && !can.contains(p));
    return added.isEmpty ? null : MockResponse.problem(422, 'No puedes dar permisos que tú no tienes.');
  }

  Set<String> _permissions(MockRequest req) => {
    for (final p in req.json['permissions'] as List? ?? const []) '$p',
  };

  MockResponse createRole(MockRequest req) {
    final s = _enter(req);
    if (s == null) return _noToken;
    final (company, can, _) = s;
    if (!can.contains('roles.manage')) return _denied;
    final name = '${req.json['name'] ?? ''}'.trim();
    if (company.roles.any((r) => r.name.toLowerCase() == name.toLowerCase())) {
      return MockResponse.problem(422, 'Ya hay un rol con ese nombre.');
    }
    final permissions = _permissions(req);
    final error = _check(can, const {}, permissions);
    if (error != null) return error;
    final id = 'rol-propio-${++_seq}';
    final role = MockRole(
      id: id,
      key: id,
      name: name,
      isSystem: false,
      scoped: req.json['scoped'] == true,
      permissions: permissions,
    );
    company.roles.add(role);
    return MockResponse.json(_role(role), status: 201);
  }

  MockResponse updateRole(MockRequest req) => _withRole(req, (role, can) {
    if (role.key == 'admin') {
      return MockResponse.problem(422, 'El rol Administrador siempre tiene todos los permisos.');
    }
    final next = _permissions(req);
    final error = _check(can, role.permissions, next);
    if (error != null) return error;
    role.permissions = next;
    _changed();
    return MockResponse.json(_role(role));
  });

  MockResponse resetRole(MockRequest req) => _withRole(req, (role, _) {
    role.permissions = role.defaults;
    _changed();
    return MockResponse.json(_role(role));
  });

  MockResponse deleteRole(MockRequest req) => _withRole(req, (role, _) {
    if (role.isSystem) return MockResponse.problem(422, 'Los roles del sistema no se borran.');
    _enter(req)!.$1.roles.remove(role);
    return MockResponse.noContent();
  });

  MockResponse _withRole(MockRequest req, MockResponse Function(MockRole role, Set<String> can) run) {
    final s = _enter(req);
    if (s == null) return _noToken;
    final (company, can, _) = s;
    if (!can.contains('roles.manage')) return _denied;
    final role = company.roles.where((r) => r.id == req.pathParams['role']).firstOrNull;
    if (role == null) return MockResponse.problem(404, 'El rol indicado no existe en esta empresa.');
    return run(role, can);
  }

  Map<String, Object?> _sound(MockCompany c, String userId) => {
    'sound': c.soundFor(userId),
    'company_sound': c.sound,
    'personal_sound': c.personal[userId],
    'personal_allowed': c.personalSound,
  };

  MockResponse sound(MockRequest req) {
    final s = _enter(req);
    if (s == null) return _noToken;
    return MockResponse.json(_sound(s.$1, s.$3.userId));
  }

  MockResponse setSound(MockRequest req) {
    final s = _enter(req);
    if (s == null) return _noToken;
    final (company, _, who) = s;
    if (!company.personalSound) {
      return MockResponse.problem(403, 'Tu empresa usa el mismo sonido para todos.');
    }
    final key = req.json['sound'];
    if (key is String) {
      company.personal[who.userId] = key;
    } else {
      company.personal.remove(who.userId);
    }
    return MockResponse.json(_sound(company, who.userId));
  }
}
