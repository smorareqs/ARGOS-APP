# Fase 8 · Pedidos del cliente (2026-12-22)

Cada tema tiene su sección. Quien haga otro tema de esta fase agrega la suya aquí.

## Tareas en equipo, fotos por punto y plantillas `[B]`

### Reglas

* `tasks.assigned_to` es el **encargado general**: responde por la custodia y cierra la tarea.
* La limpieza en equipo **cuenta para todos** en las métricas (decisión de Chris, 2026-12-23). La nómina
  no cambia: el personal está en planilla, no se paga por limpieza.
* Los **subempleados** están en `task_helpers`, cada uno con sus áreas (`areas`, vacío = ayuda en todo).
* Un área con el mismo nombre que una sección del checklist (sin distinguir mayúsculas) deja esa
  sección a cargo del subempleado. Lo que nadie tiene le toca al encargado.
* Un subempleado con secciones propias solo marca esas. Cualquiera del equipo puede iniciar la tarea;
  solo el encargado (o quien asigna tareas) la cierra. El subempleado avisa con "Terminé mi parte".
* Cada punto pide foto de antes y después, una foto o ninguna. Se define en el checklist de la
  propiedad, en la plantilla o en una sola tarea mientras está pendiente.
* Una **plantilla** guarda nombre, tipo, horario, equipo con áreas, checklist y fotos. Crear una tarea
  con ella copia los datos: cambiar la plantilla después no toca las tareas ya creadas.

### Permisos

| Acción | Permiso |
| --- | --- |
| Crear tareas y usar plantillas | `tasks.manage` |
| Crear, editar y borrar plantillas | `tasks.templates` |

### Contrato (migración `0016_task_teams`)

| Ruta | Qué hace |
| --- | --- |
| `POST /tasks` | Acepta además `title`, `helpers[{user_id, areas}]`, `items[]`, `template_id` |
| `PUT /tasks/{id}/helpers` | Cambia los subempleados y sus áreas |
| `POST /tasks/{id}/my-part` | `{done}`: el subempleado termina o reabre su parte |
| `PUT /tasks/{id}/checklist` | Checklist propio de la tarea (solo pendiente) |
| `GET /tasks/default-checklist?property_id=` | El checklist que le tocaría a la tarea |
| `GET/POST /task-templates`, `PUT/DELETE /task-templates/{id}` | Plantillas |

`TaskRead` suma `title` y `helpers`; el detalle, `can_close` y `my_helper_id`; cada punto, `done_by_name`.
Todo es aditivo: la web sigue funcionando sin cambios.

**Para A (web):** el formulario de tareas de la web todavía no ofrece equipo, fotos por punto ni plantillas.

## Configuración por el administrador `[B]`

Todo lo configurable de la app lo cambia un administrador, que puede dar cada parte a otros roles.

### 1. Roles y permisos

- `GET/POST /tenants/{id}/roles`, `PATCH/DELETE …/{role_id}` y `POST …/{role_id}/reset`. Cada rol trae
  `editable` (false solo en Administrador) y `customized` (rol de sistema con permisos ajustados).
- **Administrador** siempre tiene todo: no se edita, para que nadie se quede fuera.
- De los demás **roles de sistema** se cambian los permisos, no el nombre ni el alcance. `reset` los deja
  como los trae ARGOS.
- Nadie da un permiso que no tiene; los que son sobre lo propio (`*.own`), sí.
- Cuando una versión nueva cambia los permisos de fábrica (`default_roles.go`), la sincronización suma o
  quita solo esa diferencia y respeta lo que ajustó la empresa (`roles.base_permissions`).
- Permisos nuevos: `settings.appearance`, `settings.notifications` (solo Administrador), `tasks.templates`,
  `inventory.costs`, `hr.attendance.review` (Administrador y Supervisor).

### 2. Configuración por partes

`GET/PATCH /tenants/{id}/settings` pide el permiso de lo que se cambia; si el cambio mezcla partes, todos.

| Parte | Permiso | App | Web |
|---|---|---|---|
| Colores y logos | `settings.appearance` | Más → Configuración → Colores de la app (el logo, en la web) | Marca |
| Sonido de los avisos | `settings.notifications` | Sonido de los avisos | Avisos |
| Horarios, tolerancia, instrucciones, datos | `tenant.settings` | Horarios y reglas | Empresa |
| Plantillas y fotos de las tareas | `tasks.templates` | Tareas y plantillas | (pendiente) |
| Roles y permisos | `roles.manage` | Roles y permisos | Roles y permisos |
| Personas e invitaciones | `users.manage` | Colaboradores | Colaboradores |

Cada parte muestra "Lo puede cambiar: …" con los roles que tienen su permiso. Para sumar una parte en la app
basta una fila en `settingSections` (`settings_page.dart`), su ruta y su permiso en `settingPermissions`.

En la app los colores salen de `CustomColors`, que ya no es `const`: `applyBrand()` cambia la paleta y
`ArgosApp` redibuja todo. Los colores de estado (éxito, aviso, error) no cambian. Al cerrar sesión vuelven los
de ARGOS. Donde se ve la marca de la empresa va "Con tecnología de ARGOS".

### 2.1 Empezar con la empresa vacía

El cliente arma su empresa sin datos de demostración y sin ARGOS de por medio:

1. **Puestos propios.** Un rol nuevo empieza con un puesto común (Parqueos, Recepción, Bodega y lavandería) o
   con los permisos de otro rol. La lista está en `role_templates.dart` (app) y `role-templates.ts` (web), y
   debe ser la misma en los dos.
2. **Personas.** Se invitan por correo con cualquier rol. El enlace vence en 7 días.
3. **Lugares.** Edificios y propiedades; después los parqueos (uno, varios o un rango `E-01 a E-20`), las
   áreas comunes y las bodegas, todo desde la web.

En la app la barra inferior sale de los permisos y de las banderas de la empresa (`shell_tab.dart`): un rol
propio tiene hasta tres destinos y el resto queda en Más; a un rol del sistema que pierde un permiso se le
quita esa pestaña, y si gana uno, el destino aparece en Más o en Perfil (`/section/<id>`).

Las banderas (`reservations`, `parking`, `shared_areas`…) las pone ARGOS según el plan, no el cliente.

### 3. Sonido de los avisos

- Claves: `argos`, `brisa`, `campana`, `gota`, `system` (el del teléfono) y `silent`. Los archivos están en
  `android/app/src/main/res/raw`, `ios/Runner/Sounds` y `WEB/public/sounds`: agregar uno exige publicar una
  versión de la app.
- Android usa **un canal por sonido** (`argos_<clave>`; `system` usa `argos_default`), porque el sonido de un
  canal no se puede cambiar después de creado. iOS recibe `<clave>.wav`.
- La empresa elige el sonido (`notification_sound`) y si cada persona puede poner otro
  (`notification_sound_personal`, apagado de fábrica). El de la persona: `GET/PUT /notifications/sound`.
- `/auth/me` trae `tenant.notification_sound` ya resuelto. Con la app abierta lo toca la app (canal
  `argos/sound`); cerrada, el push.

### 4. Cambios al momento

Al cambiar un rol, los colores o el sonido, el servidor manda `session.changed` por `/ws` a quienes les toca, y
la app vuelve a leer `/auth/me`. La web lo toma al recargar.

### 5. Publicar

Migración `shared/0008_role_overrides_sound`; `argos migrate up` además sincroniza los roles.

### Tiempo de cada integrante (migración `0020_task_work_times`)

* `task_work` guarda un tramo por cada vez que alguien trabaja. Empieza al iniciar la tarea, al tocar
  "Empezar mi parte" o al marcar el primer punto; termina con "Terminé mi parte" o al cerrar la tarea.
* A quien olvidó avisar que terminó se le cuenta hasta el último punto que marcó.
* **Devolver un área**: `POST /tasks/{id}/return` acepta `areas[]`. Solo se le suma tiempo a quien tenía
  el área; si nadie la tenía, a quien marcó sus puntos, y si no, al encargado. Sin áreas vuelve a todos.
* Las acciones aceptan `at` (la hora del teléfono), para medir bien lo hecho sin conexión (hasta 24 h).
* Pausas del marcaje (desayuno y almuerzo): `tasks.PauseWork` al empezar y `tasks.ResumeWork` al volver.
* `TaskDetail` suma `work[]` (un subempleado solo ve el suyo) y `viewer_id`; `TaskRead`, `returned_areas`
  y `returned_to`.
* Métricas: el promedio de cada persona es su propio tiempo; se suman `team_cleanings`,
  `rework_minutes` y `areas[]`. Los totales cuentan cada limpieza una sola vez: usar `totals`, no sumar
  personas. Las limpiezas anteriores siguen midiéndose de inicio a fin para el encargado.
