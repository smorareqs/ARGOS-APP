/// Con qué permisos empieza un rol nuevo.
typedef RoleTemplate = ({String name, Set<String> permissions, bool scoped});

/// Lo que todo colaborador necesita para su propio trabajo.
const _own = {
  'properties.read',
  'maintenance.report',
  'hr.attendance.own',
  'hr.disciplinary.own',
  'hr.requests.own',
  'hr.evaluations.own',
  'metrics.own',
  'chat.internal',
};

/// Puestos comunes que no vienen como rol del sistema. Son los mismos de
/// `role-templates.ts` en la web.
const List<RoleTemplate> roleTemplates = [
  (name: 'Parqueos', permissions: {..._own, 'parking.read', 'parking.manage', 'reservations.read'}, scoped: false),
  (
    name: 'Recepción',
    permissions: {
      ..._own,
      'reservations.read',
      'reservations.manage',
      'reservations.checkin',
      'reservations.departure',
      'guests.read',
      'guests.manage',
      'guests.documents',
      'deposits.read',
      'deposits.manage',
      'parking.read',
      'parking.manage',
      'shared_areas.read',
      'shared_areas.book',
      'alerts.read',
      'chat.guest',
    },
    scoped: false,
  ),
  (
    name: 'Bodega y lavandería',
    permissions: {..._own, 'inventory.read', 'inventory.manage', 'inventory.checkout', 'inventory.reconcile'},
    scoped: false,
  ),
];
