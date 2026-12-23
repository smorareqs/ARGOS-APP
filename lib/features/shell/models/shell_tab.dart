import 'package:argos_app/features/auth/models/session.dart';

/// Destinos de la barra inferior (ux-ui.md §4.1).
enum ShellTab {
  today('today', 'Hoy'),
  week('week', 'Semana'),
  tickets('tickets', 'Tickets'),
  inventory('inventory', 'Inventario'),
  team('team', 'Equipo'),
  reservations('reservations', 'Reservas'),
  security('security', 'Seguridad'),
  alarms('alarms', 'Alarmas'),
  sharedAreas('areas', 'Áreas'),
  parking('parking', 'Parqueos'),
  alerts('alerts', 'Alertas'),
  properties('properties', 'Mis propiedades'),
  reports('reports', 'Reportes'),
  more('more', 'Más'),
  profile('profile', 'Perfil');

  const ShellTab(this.id, this.label);

  /// Segmento de ruta: `/home/<id>`.
  final String id;
  final String label;
}

/// Pestañas de la sesión: por rol, permisos y bandera del tenant. Un destino
/// marcado con * en ux-ui.md §4.1 solo existe si la bandera está activa.
List<ShellTab> tabsForSession(Session session) => tabsFor(
  roleKey: session.roleKey,
  permissions: session.permissions,
  features: session.tenant.features,
);

/// El administrador puede ajustar los permisos de cada rol (fase08.md), así
/// que ningún destino se muestra si el rol ya no lo puede abrir.
List<ShellTab> tabsFor({
  required String roleKey,
  required Set<String> permissions,
  required Map<String, bool> features,
}) {
  final fixed = _systemTabs[roleKey];
  if (fixed == null) return _customTabs(permissions, features);
  return [
    for (final tab in fixed)
      if (_canOpen(tab, permissions, features)) tab,
  ];
}

/// Destinos que la sesión puede abrir y que no caben en su barra: se ofrecen
/// en Más o en Perfil y se abren en `/section/<id>`.
List<ShellTab> sectionsForSession(Session session) => sectionsFor(
  roleKey: session.roleKey,
  permissions: session.permissions,
  features: session.tenant.features,
);

List<ShellTab> sectionsFor({
  required String roleKey,
  required Set<String> permissions,
  required Map<String, bool> features,
}) {
  // El propietario consulta sus reservas y tareas dentro de cada propiedad.
  if (roleKey == 'owner') return const [];
  final tabs = tabsFor(roleKey: roleKey, permissions: permissions, features: features);
  return [
    for (final tab in _operation)
      if (!tabs.contains(tab) && _canOpen(tab, permissions, features)) tab,
  ];
}

/// Roles del sistema (ux-ui.md §4.1). Ama de llaves lleva la limpieza del día
/// y el jefe de mantenimiento, las órdenes (fase 7).
const _systemTabs = {
  'cleaner': [ShellTab.today, ShellTab.week, ShellTab.inventory, ShellTab.alerts, ShellTab.profile],
  'maintenance': [ShellTab.today, ShellTab.tickets, ShellTab.inventory, ShellTab.alerts, ShellTab.profile],
  'supervisor': [ShellTab.today, ShellTab.team, ShellTab.reservations, ShellTab.alerts, ShellTab.more],
  'admin': [ShellTab.today, ShellTab.team, ShellTab.reservations, ShellTab.alerts, ShellTab.more],
  'housekeeper': [ShellTab.today, ShellTab.team, ShellTab.reservations, ShellTab.alerts, ShellTab.more],
  'maintenance_lead': [ShellTab.today, ShellTab.tickets, ShellTab.team, ShellTab.alerts, ShellTab.more],
  'security': [ShellTab.security, ShellTab.alarms, ShellTab.sharedAreas, ShellTab.alerts, ShellTab.profile],
  'owner': [ShellTab.properties, ShellTab.reports, ShellTab.profile],
};

/// Pantallas de operación, de la más a la menos usada en campo.
const _operation = [
  ShellTab.today,
  ShellTab.security,
  ShellTab.parking,
  ShellTab.reservations,
  ShellTab.team,
  ShellTab.tickets,
  ShellTab.inventory,
  ShellTab.sharedAreas,
  ShellTab.alarms,
];

/// Lo que solo se abre desde Más.
const _onlyInMore = {
  'metrics.team',
  'metrics.all',
  'hr.attendance.review',
  'tasks.templates',
  'properties.manage',
};

bool _canOpen(ShellTab tab, Set<String> permissions, Map<String, bool> features) {
  bool can(String permission) => permissions.contains(permission);
  bool flag(String key) => features[key] ?? false;

  return switch (tab) {
    ShellTab.today => can('tasks.read') || can('tasks.execute'),
    ShellTab.week => can('tasks.execute'),
    ShellTab.team => can('tasks.assign'),
    ShellTab.tickets => can('maintenance.read'),
    ShellTab.inventory => can('inventory.read'),
    ShellTab.reservations => flag('reservations') && can('reservations.read'),
    ShellTab.security || ShellTab.alarms => flag('reservations') && can('security.dashboard'),
    ShellTab.sharedAreas => flag('shared_areas') && can('shared_areas.read'),
    ShellTab.parking => flag('parking') && can('parking.read'),
    ShellTab.properties => can('properties.read'),
    ShellTab.reports => can('metrics.all'),
    ShellTab.alerts || ShellTab.more || ShellTab.profile => true,
  };
}

/// Roles que creó la empresa: hasta tres destinos según sus permisos. Si hay
/// más de lo que cabe, la última pestaña es Más.
List<ShellTab> _customTabs(Set<String> permissions, Map<String, bool> features) {
  final open = [
    for (final tab in _operation)
      if (_canOpen(tab, permissions, features)) tab,
  ];
  final more = open.length > 3 || permissions.any(_onlyInMore.contains);
  return [...open.take(3), ShellTab.alerts, if (more) ShellTab.more else ShellTab.profile];
}
