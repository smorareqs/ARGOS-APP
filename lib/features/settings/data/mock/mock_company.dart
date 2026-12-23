import 'package:argos_app/core/network/mock/mock_backend.dart';
import 'package:argos_app/features/settings/data/mock/mock_default_roles.dart';

/// Quién hace una petición: usuario, empresa y rol.
typedef MockCaller = ({String userId, String tenantId, String roleKey});

typedef MockPerson = ({String userId, String fullName, String email, String roleKey});

/// Configuración y roles de cada empresa en el modo simulado. La comparten
/// las rutas de sesión (`/auth/me`) y las de configuración.
class MockCompanies {
  MockCompanies._();

  static final _all = Expando<MockCompanies>();

  static MockCompanies of(MockBackend backend) => _all[backend] ??= MockCompanies._();

  final _byTenant = <String, MockCompany>{};

  /// Lo pone el módulo de sesión, que es quien sabe leer el token.
  MockCaller? Function(MockRequest request) whoIs = (_) => null;

  /// También suyos: las cuentas de una empresa y las invitaciones.
  List<MockPerson> Function(String tenantId) people = (_) => const [];
  void Function(String userId, String tenantId, String roleKey) setRole = (_, _, _) {};
  void Function(String token, String tenantId, String roleKey, String email) invite = (_, _, _, _) {};
  void Function(String token) cancelInvitation = (_) {};

  bool can(MockRequest request, String permission) {
    final who = whoIs(request);
    return who != null && company(who.tenantId).role(who.roleKey).permissions.contains(permission);
  }

  MockCompany company(String tenantId) => _byTenant.putIfAbsent(tenantId, MockCompany.new);
}

class MockCompany {
  Map<String, String>? brand;
  String sound = 'argos';
  bool personalSound = false;

  final suspended = <String>{};

  /// Invitaciones sin aceptar: el id es el token del enlace.
  final invitations = <({String id, String email, String roleKey})>[];

  /// usuario → sonido elegido.
  final personal = <String, String>{};

  Map<String, Object?> fields = {
    'checkin_time': '15:00',
    'checkout_time': '11:00',
    'checkout_alarm_minutes': 30,
    'late_grace_minutes': 10,
    'breakfast_minutes': 30,
    'lunch_minutes': 30,
    'guest_instructions': 'La recepción está en el primer nivel. El wifi viene en tu tarjeta de bienvenida.',
  };

  final roles = [
    for (final r in mockDefaultRoles)
      MockRole(id: 'rol-${r.key}', key: r.key, name: r.name, isSystem: true, scoped: r.scoped, permissions: {
        ...r.permissions,
      }),
  ];

  MockRole role(String key) => roles.firstWhere((r) => r.key == key);

  String soundFor(String userId) => personalSound ? personal[userId] ?? sound : sound;
}

class MockRole {
  MockRole({
    required this.id,
    required this.key,
    required this.name,
    required this.isSystem,
    required this.scoped,
    required this.permissions,
  });

  final String id;
  final String key;
  final String name;
  final bool isSystem;
  final bool scoped;
  Set<String> permissions;

  Set<String> get defaults => {
    for (final r in mockDefaultRoles)
      if (r.key == key) ...r.permissions,
  };

  bool get customized =>
      isSystem && (permissions.length != defaults.length || !permissions.containsAll(defaults));
}
