/// Permisos en español, por módulo. Son los de `permission-labels.ts` de la
/// web y el catálogo de `permissions.go`; uno que falte aquí igual se muestra
/// con su clave.
class PermissionModule {
  const PermissionModule(this.name, this.labels);

  final String name;

  /// clave → qué permite.
  final Map<String, String> labels;
}

/// Los que abren la pantalla de Configuración.
const settingPermissions = [
  'users.manage',
  'roles.manage',
  'settings.appearance',
  'settings.notifications',
  'tenant.settings',
  'tasks.templates',
];

const permissionModules = [
  PermissionModule('Configuración', {
    'settings.appearance': 'Cambiar los colores y el logo',
    'settings.notifications': 'Cambiar el sonido de los avisos',
    'tenant.settings': 'Editar datos y horarios de la empresa',
    'tenant.billing': 'Ver y pagar la facturación',
    'roles.manage': 'Editar roles y permisos',
  }),
  PermissionModule('Colaboradores', {
    'users.read': 'Ver colaboradores',
    'users.manage': 'Invitar, suspender y cambiar roles',
  }),
  PermissionModule('Propiedades', {
    'properties.read': 'Ver propiedades',
    'properties.manage': 'Crear y editar propiedades',
    'properties.access_info': 'Ver códigos y llaves de acceso',
  }),
  PermissionModule('Tareas', {
    'tasks.read': 'Ver el itinerario',
    'tasks.manage': 'Crear y cancelar tareas',
    'tasks.assign': 'Asignar y reprogramar',
    'tasks.execute': 'Hacer tareas en la app',
    'tasks.validate': 'Validar o devolver tareas',
    'tasks.housekeeping': 'Tareas de limpieza e inspección',
    'tasks.maintenance': 'Tareas de mantenimiento',
    'tasks.templates': 'Configurar tareas, fotos y plantillas',
  }),
  PermissionModule('Inventario', {
    'inventory.read': 'Ver inventario',
    'inventory.manage': 'Entradas, ajustes y artículos',
    'inventory.checkout': 'Sacar artículos a custodia',
    'inventory.reconcile': 'Conciliar diferencias',
    'inventory.costs': 'Ver y registrar precios y facturas',
  }),
  PermissionModule('Mantenimiento', {
    'maintenance.read': 'Ver incidencias y equipos',
    'maintenance.report': 'Reportar incidencias',
    'maintenance.manage': 'Gestionar equipos y proveedores',
    'maintenance.assign': 'Asignar incidencias',
    'maintenance.execute': 'Resolver incidencias en la app',
  }),
  PermissionModule('Reservas y huéspedes', {
    'reservations.read': 'Ver reservas',
    'reservations.manage': 'Crear, editar y cancelar reservas',
    'reservations.checkin': 'Registrar check-in y check-out',
    'reservations.departure': 'Marcar que el huésped ya salió',
    'guests.read': 'Ver huéspedes',
    'guests.manage': 'Editar huéspedes y lista negra',
    'guests.documents': 'Ver documentos de identidad',
    'deposits.read': 'Ver depósitos',
    'deposits.manage': 'Cobrar y devolver depósitos',
  }),
  PermissionModule('Parqueos y áreas comunes', {
    'parking.read': 'Ver parqueos',
    'parking.manage': 'Asignar y bloquear espacios',
    'shared_areas.manage': 'Configurar áreas comunes',
    'shared_areas.book': 'Reservar áreas comunes',
    'shared_areas.read': 'Ver áreas comunes',
  }),
  PermissionModule('Asistencia y personal', {
    'hr.attendance.own': 'Marcar su propia asistencia',
    'hr.attendance.manage': 'Ver y corregir asistencia',
    'hr.attendance.review': 'Revisar justificaciones de llegadas tarde',
    'hr.payroll.manage': 'Calcular y cerrar nómina',
    'hr.payroll.export': 'Descargar nómina y boletas',
    'hr.disciplinary.manage': 'Registrar acciones disciplinarias',
    'hr.disciplinary.own': 'Ver sus propias acciones',
    'hr.schedules.manage': 'Turnos de todas las áreas',
    'hr.schedules.team': 'Armar el cuadro de turnos de su área',
    'hr.requests.own': 'Pedir vacaciones, permisos y cambios',
    'hr.requests.team': 'Aprobar las solicitudes de su área',
    'hr.requests.manage': 'Aprobar todas las solicitudes',
    'hr.evaluations.own': 'Ver sus propias evaluaciones',
    'hr.evaluations.team': 'Evaluar a las personas de su área',
    'hr.evaluations.manage': 'Evaluar a todos y editar los formatos',
  }),
  PermissionModule('Métricas y control', {
    'metrics.own': 'Ver sus propias métricas',
    'metrics.team': 'Ver métricas de su equipo',
    'metrics.all': 'Ver todas las métricas',
    'alerts.read': 'Ver alertas',
    'alerts.manage': 'Reconocer y resolver alertas',
    'security.dashboard': 'Tablero de seguridad',
    'audit.read': 'Ver la bitácora',
    'reports.export': 'Exportar reportes',
  }),
  PermissionModule('Chat', {'chat.internal': 'Chat interno', 'chat.guest': 'Chat con huéspedes'}),
];

/// Nadie da un permiso que no tiene; los que son sobre lo propio (`*.own`), sí.
bool canGrant(Set<String> mine, String permission) => permission.endsWith('.own') || mine.contains(permission);
