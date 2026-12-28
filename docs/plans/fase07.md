# Fase 7 — Ajustes tras la demo con el cliente

> Estado: Persona A terminada (backend y web, 2026-12-06; cuadro armado día por día §4.7,
> 2026-12-15; evaluaciones §4.8, 2026-12-22); falta la parte de Persona B (cola
> del itinerario, adjuntos del chat, notificaciones y app). Origen: demo del 2026-12-04 con el cliente (mensajes de las 10:38 a 10:49
> y comentarios en la llamada). Parte de Persona A: roles, cronograma de mantenimiento, turnos
> rotativos, solicitudes de RRHH, salida de huéspedes, archivos de chat y toda la web. Parte de
> Persona B: cola del itinerario por orden de salida, adjuntos del chat y las pantallas de la
> app (§3).

## 1. Qué pidió el cliente

| # | Pedido (palabras del cliente) | Cómo se resuelve |
| --- | --- | --- |
| 1 | "Ama de llaves solo se encarga de las diarias; el jefe de mantenimiento, de todo lo demás por separado: que mande gente y que pueda ver el cronograma." | Dos roles de sistema nuevos, **Ama de llaves** y **Jefe de mantenimiento**, y permisos por área de tarea (§4.1). Cronograma de mantenimiento con órdenes programadas (§4.2). |
| 2 | "Fotos y videos que puedan mandarse en cualquier chat." | Adjuntos de foto y video en conversaciones internas y con huéspedes (§4.6). |
| 3 | "Cambio de turno, vacaciones: solicitar." | Solicitudes del colaborador con aprobación (§4.4). |
| 4 | "Permisos de trabajo." | Se entiende como **permiso para ausentarse** (cita médica, IGSS, trámite, duelo…): tercer tipo de solicitud (§4.4). Si el cliente se refería a permisos de seguridad para trabajos de riesgo, se agrega aparte. |
| 5 | "Horas de trabajo rotativo." | Turnos y rotaciones por colaborador, con cuadro de turnos (§4.3). |
| 6 | El itinerario no puede tener un orden fijo: las habitaciones se limpian en el orden en que van saliendo los huéspedes. | Las limpiezas de salida dejan de tener hora fija; entran a una cola cuando el huésped sale, en orden de salida (§4.5). |
| 7 | Cambiar el menú: sin íconos arriba e íconos más dibujados. | Hecho en la web el 2026-12-06: sin barra de secciones, menú en lista con íconos dibujados a tinta (WEB/docs/DISENO.md). |
| 8 | (2026-12-15) Su hoja "Calendario de Horarios": una pestaña por semana, una fila por colaborador y cada día pintado con su nomenclatura (día completo, media jornada, descanso, permiso, asueto, oficina, garita, Entre Arenas), a veces con nota ("repone 3 horas"). | Cuadro armado día por día con su misma nomenclatura, que arma quien tenga el rol (§4.7). |
| 9 | (2026-12-22) Cuatro formatos en papel para evaluar al personal: desempeño semanal, actitud, calidad de limpieza y calidad de lavandería. | Evaluaciones con formatos por empresa; los cuatro quedan como plantillas de ARGOS para cualquier empresa (§4.8). |

## 2. Decisiones (2026-12-06)

* **Áreas de tarea como permisos.** El catálogo sigue fijo en código: `tasks.housekeeping`
  (limpieza de salida, profunda, repaso, inspección y revisión de salida) y `tasks.maintenance`
  (tareas de mantenimiento). Una tarea solo se ve, crea, asigna o valida si el rol tiene el
  permiso de su área además del `tasks.*` de la acción. Los roles personalizados que ya tenían
  algún `tasks.*` reciben las dos áreas en la migración, así nadie pierde lo que veía.
* **Área del colaborador.** `employees.area` (`housekeeping`, `maintenance`, `front_desk`,
  `security`, `admin`, `other`) decide quién aprueba sus solicitudes: quien tiene
  `hr.requests.team` aprueba las de su misma área; `hr.requests.manage`, las de todos.
* **Salida real del huésped.** La limpieza empieza cuando el huésped sale, no a una hora fija.
  Cualquiera con `reservations.departure` (ama de llaves, seguridad, recepción) marca "Ya salió"
  antes de la hora oficial; los canales sin check-in formal siguen saliendo solos a su hora si
  nadie la marcó antes. La cola se ordena por la hora de salida real, sin orden manual.
* **Vacaciones.** 15 días hábiles por cada año de servicio continuo (Código de Trabajo de
  Guatemala), contados sobre los días en que el colaborador tiene turno. Quien aprueba puede
  corregir los días contados. Los asuetos aún no se descuentan (pendiente: tabla de asuetos).
* **Permisos con goce** sugeridos por motivo (los confirma RR. HH. del cliente al aprobar):
  matrimonio 5 días, fallecimiento de cónyuge, padres o hijos 3 días, nacimiento de hijo 2 días,
  cita médica o del IGSS y citación judicial el tiempo necesario. Personal, estudio y otro, sin
  goce salvo que quien aprueba diga lo contrario.
* **Videos del chat.** MP4, MOV o WebM de hasta 100 MB; fotos PNG, JPG o WebP de hasta 15 MB.
  Hasta 10 adjuntos por mensaje. La app comprime el video antes de subirlo.
* **Supervisión aprueba todas las áreas** (decidido al construir): el área `admin` con
  `hr.requests.team` ve y aprueba las solicitudes de todas las áreas; así el supervisor cubre
  cuando el ama de llaves o el jefe de mantenimiento no están. Nadie aprueba la suya.
* **Tope de vacaciones acumuladas:** se cuentan como máximo 5 períodos (5 años × 15 días), por
  el art. 136 del Código de Trabajo (prescripción). **Pendiente con el cliente:** el saldo de
  arranque de quienes ya tenían vacaciones gozadas antes de ARGOS (hoy todo cuenta desde la
  fecha de ingreso, sin días gozados previos).

## 3. Reparto

| | Persona A | Persona B |
| --- | --- | --- |
| Migraciones | `shared/0006_task_areas` (permisos por área en roles personalizados), `tenant/0011_hr_rotations_requests`, `tenant/0013_roster_plan`, `tenant/0014_evaluations` | `task_queue_chat_media` (número: reparto.md §5) |
| Backend | `authz` (permisos y roles nuevos), `employees` (área, turnos, rotaciones, cuadro de turnos), `hr_requests` (módulo nuevo), `maintenance` (órdenes programadas y cronograma), `reservations` (marcar salida), `files` (adjuntos de chat), `evaluations` (módulo nuevo) | `tasks` (áreas en el alcance, cola por orden de salida, `ready_at`/`due_at`, "tomar la siguiente"), `chat` (adjuntos), `notifications` (eventos nuevos de §4.4 y §4.8) |
| Web | Menú; Itinerario "Hoy" (cola); Mantenimiento "Cronograma"; RRHH "Solicitudes" y "Turnos"; área en la ficha del colaborador; RRHH "Evaluaciones"; adjuntos en el Chat; permisos nuevos en Roles | — |
| App | — | Cola del día y "Tomar la siguiente" (cleaner), "Ya salió" (ama de llaves y seguridad), Mis turnos, Mis solicitudes (nueva, cancelar, aceptar un cambio de turno de otro), Mis evaluaciones (ver y dar acuse), adjuntar foto y video en el chat, inicio por rol para Ama de llaves y Jefe de mantenimiento |
| Hito de integración | Una salida marcada en la web pone la habitación en la cola de la app; un cambio de turno pedido en la app lo acepta el compañero y lo aprueba la ama de llaves en la web; un video enviado desde la app se reproduce en la web. | |

## 4. Diseño y contratos

### 4.1 Roles y permisos (Persona A)

Permisos nuevos:

| Permiso | Para qué |
| --- | --- |
| `tasks.housekeeping` | Tareas de limpieza e inspección |
| `tasks.maintenance` | Tareas de mantenimiento |
| `reservations.departure` | Marcar que el huésped ya salió |
| `hr.schedules.manage` | Turnos, rotaciones y cuadro de todas las áreas |
| `hr.schedules.team` | Armar el cuadro de turnos de su área (§4.7; el área `admin` arma todas) |
| `hr.requests.own` | Pedir vacaciones, permisos y cambios de turno |
| `hr.requests.team` | Aprobar las solicitudes de su área |
| `hr.requests.manage` | Aprobar todas las solicitudes |

Roles de sistema nuevos (se siembran en todas las empresas con `argos migrate up`):

| Rol | Clave | Web | App | Permisos |
| --- | --- | --- | --- | --- |
| Ama de llaves | `housekeeper` | Sí | Sí | Propiedades (ver, acceso); colaboradores (ver); tareas (ver, crear, asignar, validar, ejecutar) **solo de limpieza**; inventario completo; mantenimiento (ver y reportar); reservas (ver) y marcar salida; solicitudes propias y de su área; métricas propias y de equipo; alertas (ver); chat interno |
| Jefe de mantenimiento | `maintenance_lead` | Sí | Sí | Propiedades (ver, acceso); colaboradores (ver); tareas **solo de mantenimiento**; inventario (ver, retirar); mantenimiento completo; reservas (ver, para programar en unidades ocupadas); alertas (ver y gestionar); solicitudes propias y de su área; métricas propias y de equipo; chat interno |

Cambios en los roles existentes: todos los que ejecutan o ven tareas reciben su área (`cleaner` y
`housekeeper` → limpieza; `maintenance` y `maintenance_lead` → mantenimiento; `admin`,
`supervisor` y `owner` → ambas). `hr.requests.own` para todo el personal; `hr.requests.team` para
`supervisor`; `reservations.departure` para `admin`, `supervisor`, `housekeeper` y `security`.
`hr.schedules.team` (2026-12-15) para `housekeeper`, `maintenance_lead` y `supervisor`; `admin`
y `owner` lo tienen por tener todos.

**Para B (tareas):** `GET /tasks` y toda acción sobre una tarea filtran además por área: tipo
`maintenance` exige `tasks.maintenance`; los demás tipos, `tasks.housekeeping`. Fuera de área se
responde 404, igual que fuera de alcance.

### 4.2 Cronograma de mantenimiento (Persona A)

`maintenance_tickets` suma `scheduled_for date null` (día en que va la persona o el proveedor).

| Ruta | Permiso | Respuesta |
| --- | --- | --- |
| `GET /maintenance/schedule?from=&to=` (máx. 62 días) | `maintenance.read` | `{items: ScheduleItem[], unscheduled: Ticket[]}` |
| `POST /tickets/{ticket_id}/schedule` `{date: AAAA-MM-DD \| null, assignee_id?, vendor_id?, note?}` | `maintenance.assign` o `maintenance.manage` | `Ticket`; `null` lo saca del cronograma; con `assignee_id` o `vendor_id` también asigna. Publica `ticket.scheduled` (y `ticket.assigned` si asignó) |

`ScheduleItem`: `{kind: plan|ticket, id, date, title, status, overdue, asset {id, name, category} | null,
property_code, building_name, assignee {id, name} | null, vendor {id, name} | null, plan_id, ticket_number}`.
Los planes se proyectan: `next_due_at` y cada `frequency_days` después, dentro del rango;
`overdue` si la fecha ya pasó y no hay orden abierta. `unscheduled`: incidencias abiertas o
asignadas sin `scheduled_for`.

### 4.3 Turnos y horario rotativo (Persona A)

Tablas (migración `tenant/0011_hr_rotations_requests`):

* `shift_templates`: `name varchar(48)`, `code varchar(4)` (M, T, N, 24…), `starts_at time`,
  `ends_at time` (si es menor o igual que el inicio, el turno cruza la medianoche), `color
  varchar(16)`, `is_active bool`.
* `employee_rotations`: `employee_id` (único), `starts_on date` (día 1 del ciclo),
  `cycle_days smallint` (1–56).
* `employee_rotation_slots`: `rotation_id`, `position smallint` (0…cycle_days-1),
  `shift_template_id uuid null` (null = descanso).
* `employees.area` (ver §2).

Si un colaborador tiene rotación, manda la rotación; si no, su horario semanal de siempre.

| Ruta | Permiso | Notas |
| --- | --- | --- |
| `GET /shift-templates` | `hr.schedules.manage`, `hr.schedules.team`, `hr.requests.team` o `hr.requests.own` | Activos primero |
| `POST /shift-templates`, `PATCH /shift-templates/{id}` | `hr.schedules.manage` | 422 `body.code` repetido |
| `PUT /employees/{id}/rotation` `{starts_on, slots: [template_id \| null]}` · `DELETE` | `hr.schedules.manage` | `slots` es el ciclo completo |
| `GET /roster?from=&to=&area=` (máx. 62 días) | `hr.schedules.manage` o `hr.requests.manage` (todos), `hr.requests.team` o `hr.schedules.team` (su área) | Cuadro de turnos |
| `GET /roster/me?from=&to=` | `hr.requests.own` | Mis turnos (app) |

`Roster`: `{from, to, people: [{employee_id, user_id, full_name, position, area, mode: weekly|rotating,
can_plan, days: [{date, shift: {label, code, color, starts_at, ends_at, crosses_midnight} | null,
kind: shift|rest|leave|holiday, note | null, source: weekly|rotation|plan|swap,
absence: {request_id, type, reason} | null}]}]}`. `kind`, `note`, `source: plan` y `can_plan` se
sumaron el 2026-12-15 (§4.7). Colores de turno: `sage`, `sun`, `sky`, `ink`, `clay`, `rose`,
`plum` y (§4.7) `aqua`, `olive`, `slate`.

### 4.4 Solicitudes: vacaciones, permisos y cambio de turno (Persona A)

Tabla `employee_requests`: `number` (identidad), `employee_id`, `type` (`vacation`, `leave`,
`shift_swap`), `status` (`awaiting_peer`, `pending`, `approved`, `rejected`, `cancelled`),
`starts_on`, `ends_on`, `start_time`/`end_time` (permiso por horas), `days numeric(4,1)`,
`leave_reason` (`medical`, `igss`, `personal`, `bereavement`, `marriage`, `birth`, `court`, `study`,
`other`), `with_pay bool null`, `peer_employee_id`, `peer_date`, `peer_responded_at`, `note`,
`decision_note`, `decided_by`, `decided_at`, `file_id` (constancia), `created_by`.

Reglas:
* Vacaciones: no se pueden pedir más días de los disponibles; no se cruzan con otra solicitud
  pendiente o aprobada del mismo colaborador; se cuentan los días con turno del rango.
* Permiso: un día o un rango; si es por horas, el mismo día con hora de inicio y fin.
* Cambio de turno: el colaborador ofrece su turno de `starts_on` a cambio del turno de un
  compañero en `peer_date` (puede ser el mismo día). Ambos deben tener turno ese día. Primero
  acepta el compañero (`awaiting_peer` → `pending`); si rechaza, queda `rejected`. Al aprobarse,
  el cuadro de turnos intercambia los dos turnos.
* Nadie aprueba su propia solicitud. Rechazar pide motivo. El colaborador cancela mientras esté
  pendiente o antes de que empiece.

| Ruta | Permiso | Notas |
| --- | --- | --- |
| `GET /hr/requests?status=&type=&employee_id=&mine=` | `hr.requests.own` (las suyas y las que debe aceptar), `.team` (su área), `.manage` (todas) | Página por cursor |
| `GET /hr/requests/{id}` | ídem | |
| `POST /hr/requests` | `hr.requests.own`; `employee_id` de otro solo con `.manage` | 422 `body.ends_on` "Solo te quedan N días", `body.starts_on` (se cruza o ya pasó), `body.peer_date` (sin turno) |
| `POST /hr/requests/{id}/peer` `{accept, note?}` | el compañero | |
| `POST /hr/requests/{id}/approve` `{note?, days?, with_pay?}` · `/reject` `{note}` | `.team` (su área) o `.manage` | |
| `POST /hr/requests/{id}/cancel` | quien la pidió o `.manage` | |
| `GET /hr/vacation-balance?employee_id=` | el propio colaborador o quien aprueba | `{employee_id, hire_date, years, per_year, earned, taken, pending, available, next_on}` |
| `GET /hr/leave-reasons` | `hr.requests.own` o quien aprueba | Catálogo de motivos con `with_pay` y `days` sugeridos (para el formulario de la app) |
| `GET /hr/coworkers?date=` | `hr.requests.own` | Compañeros de la misma área con su turno ese día (para elegir con quién cambiar) |

`EmployeeRequest`: `{id, number, type, status, employee {id, user_id, full_name, position, area},
starts_on, ends_on, start_time, end_time, days, leave_reason, with_pay, peer {id, full_name} | null,
peer_date, note, decision_note, decided_by_name, decided_at, file_url, created_at,
can {approve, reject, cancel, respond}}`.

**Para B (notificaciones):** el bus publica `hr_request.created` (a quienes aprueban; se emite
cuando la solicitud **entra** a `pending`: al crearla, o al aceptar el compañero en un cambio de
turno),
`hr_request.peer_needed` (al compañero), `hr_request.decided` y `hr_request.cancelled` (al
colaborador). Data: `EmployeeRequestEvent{Request, RecipientUserIDs}`.

### 4.5 Itinerario por orden de salida (contrato para B; la web lo consume)

Problema: con hora y orden fijos se pierde tiempo, porque no se sabe qué habitación sale primero.

* `tasks` suma `ready_at timestamptz null` (cuándo se puede limpiar) y `due_at timestamptz
  null` (cuándo tiene que estar lista: el check-in de la siguiente reserva o el fin del día).
  Las limpiezas de salida se crean **sin ventana horaria**.
* Al recibir `reservation.checked_out` (Persona A; trae `checked_out_at`), B pone `ready_at` en
  la limpieza de esa reserva (la crea si no existe) y avisa.
* Una tarea sin reserva se pone lista con `POST /tasks/{id}/ready` (`tasks.assign`, o quien la
  tiene asignada).
* `GET /tasks/queue?date=` → `{date, waiting[], ready[], in_progress[], done[]}`. Cada elemento es
  la tarea más `reservation {id, code, guest_name, check_out_time, checked_out_at} | null` y
  `next_arrival {code, check_in_time} | null`. `waiting`: salidas del día aún en casa, por hora
  de salida prevista; `ready`: por `ready_at` (primero la que salió primero).
* `POST /tasks/queue/next` (cleaner) asigna al que llama la más antigua de `ready` sin
  responsable dentro de sus propiedades; 404 si no hay.
* Retraso de una limpieza de salida: no terminada al llegar `due_at`; ya no por ventana.

**Persona A:** `POST /reservations/{id}/check-out` acepta también `reservations.departure` (marcar
"Ya salió" antes de la hora oficial).

### 4.6 Fotos y videos en el chat (contrato para B; archivos de Persona A)

Archivos (Persona A): `chat/photo` (PNG, JPG, WebP, 15 MB) y `chat/video` (MP4, MOV, WebM,
100 MB), privados: no se leen por `GET /files/{id}/url`, el chat firma sus URL. Los sube
quien tiene `chat.internal` o `chat.guest`.

Para B:
* `messages.file_id` se reemplaza por `message_attachments (message_id, file_id, position)`.
* `POST /chat/conversations/{id}/messages` `{body?, file_ids?: uuid[] (máx. 10)}`: exige texto o
  adjuntos; cada archivo `ready`, del mismo tenant y subido por quien envía.
* `Message.attachments: [{file_id, kind: image|video, content_type, url, size_bytes, name}]` con
  URL firmada (vigencia de 15 min); desaparece `file_url`.

### 4.7 Cuadro armado día por día (Persona A; contrato para B)

Origen: la hoja del cliente (fila 8 de §1). Cada semana arman a mano qué hace cada persona cada
día; la rotación de §4.3 no alcanza porque cambia de una semana a otra. Su nomenclatura queda como
turnos de la leyenda más tres estados de día:

| Hoja del cliente | En ARGOS |
| --- | --- |
| Día completo (07:30–16:30; domingo 08:00–17:00) | Turno `DC`; el domingo, con otro horario ese día |
| Media jornada ("a partir de las 11:30" / "descanso de 7:30 a 11:30") | Turno `MJ` 07:30–11:30; la tarde, `MJ` con otro horario 11:30–16:30 |
| Oficina, Garita (16:00–07:00), Entre Arenas | Turnos `OF`, `G`, `EA` |
| Descanso, Permiso, Asueto | `kind` `rest`, `leave`, `holiday` (sin turno) |
| Notas ("repone 3 horas", "Oficina/Breogán") | `note` de la celda (máx. 120) |

Tabla (migración `tenant/0013_roster_plan`): `roster_entries (employee_id, date)` como llave,
`kind` (`shift`, `rest`, `leave`, `holiday`), `shift_template_id null`, `starts_at`/`ends_at
null` (otro horario ese día), `note`, `updated_by`, `updated_at`. Un día armado manda sobre la
rotación y el horario semanal; encima van los cambios de turno y las ausencias aprobadas (orden:
base → armado → cambio → ausencia). Los días de vacaciones y la validación de un cambio de turno
cuentan con lo armado (un asueto o un descanso armado no cuenta como día con turno).

| Ruta | Permiso | Notas |
| --- | --- | --- |
| `POST /roster/plan` `{days: [{employee_id, date, kind: shift\|rest\|leave\|holiday\|clear, shift_template_id?, starts_at?, ends_at?, note?}]}` (1–500 celdas, rango ≤ 62 días) | `hr.schedules.manage` (todas las áreas) o `hr.schedules.team` (su área; área `admin`: todas) | Responde `Roster` de las personas tocadas, del primer al último día. `clear` vuelve a la rotación u horario semanal. 404 persona fuera de su alcance; 422 `body.days[i].kind`, `.shift_template_id` (turno apagado o inexistente), `.starts_at`, `.note`, `.date` (antes del ingreso) |
| `POST /roster/plan/copy` `{from, to, area?}` | ídem | Copia turnos y descansos de los 7 días desde `from` a los 7 desde `to` (reemplaza lo armado ahí). Permisos, asuetos y notas no se copian. 422 `body.from` si no hay nada armado; `body.to` si es la misma semana |

`can_plan` en cada persona de `GET /roster` dice si quien pide puede armarle días (siempre `false`
en `/roster/me`).

**Para B:**
* **Mis turnos (app):** `GET /roster/me` ya trae lo armado: `source: plan`, `kind` y `note`.
  Pintar `rest` como descanso, `leave` como permiso y `holiday` como asueto (no "sin turno"), y
  mostrar `note` bajo el horario. Colores nuevos `aqua`, `olive`, `slate` (hex en la web:
  `#c9eef0/#155e64`, `#e3dbbd/#5b5220`, `#d2d7db/#2f373e`).
* **Notificación:** evento `roster.planned` con `RosterPlannedEvent{From, To, EmployeeIDs,
  RecipientUserIDs}` (los usuarios cuyos días cambiaron, menos quien armó); también al copiar.
  Texto sugerido: "Tu horario de la semana cambió".
* La app no arma el cuadro: se arma en la web.

### 4.8 Evaluaciones del personal (Persona A; contrato para B)

Origen: cuatro formatos en papel del cliente (fila 9 de §1): desempeño semanal, actitud, calidad de
limpieza y calidad de lavandería. Se hicieron genéricos: ARGOS los ofrece como **plantillas** y cada
empresa **copia** la que quiera y la edita, o arma la suya. Editar o borrar un formato no cambia lo ya
evaluado: cada evaluación guarda el formato que tenía ese día.

| Permiso | Para qué | Roles |
| --- | --- | --- |
| `hr.evaluations.own` | Ver las propias (solo las compartidas) y dar acuse | Todo el personal (no el propietario ni el huésped) |
| `hr.evaluations.team` | Evaluar a su área (el área `admin`, a todas) | `housekeeper`, `maintenance_lead`, `supervisor`, `admin` |
| `hr.evaluations.manage` | Evaluar a todos y administrar los formatos | `admin` |

Tablas (migración `tenant/0014_evaluations`): `evaluation_templates` (formatos de la empresa;
`catalog_key` dice de qué plantilla salió) y `evaluations` (copia del nombre y del formato,
respuestas, puntaje, nivel y acuse).

**Un formato (`definition`)** tiene `instructions`, `share_with_employee`, `asks_property`,
`scale` (valores de mayor a menor), `sections[].items[]` y `bands`:

| Tipo de punto | Respuesta | Suma al puntaje |
| --- | --- | --- |
| `rating` | `value` = puntos de la escala; `rubric[i]` describe `scale[i]` (vacío = sin descripción) | Sí |
| `choice` | `value` = posición en `options`, desde 0 | No |
| `number` | `value` entre `min` y `max` | No |
| `text` | `text` | No |

* Un `rating` opcional sin calificar no cuenta en el máximo.
* `bands` son los niveles del resultado (`min_percent`, `label`, `detail`, `tone`
  `success|warning|danger`). En porcentaje, para que sirvan si cambian las preguntas. Sin `bands`,
  solo hay puntaje (`result_label` es `null`).
* `share_with_employee: true`: la persona la ve y da su acuse. `false`: es **interna**; para la
  persona evaluada no existe (404) y no hay evento.

| Ruta | Permiso | Notas |
| --- | --- | --- |
| `GET /evaluations?mine&employee_id&template_id&pending&cursor&limit` | cualquiera de los tres | `mine=true`: solo las propias. `pending=true`: compartidas sin acuse. `can.edit` y `can.acknowledge` dicen qué puede hacer quien la pide |
| `GET /evaluations/{id}` | ídem | Agrega `definition` y `answers`. Fuera de alcance: 404 |
| `POST /evaluations` `{template_id, employee_id, evaluated_on, property_id?, answers: [{item_id, value?, text?, note?}]}` | `.team` o `.manage` | 422 en `body.answers.<item_id>`, `body.employee_id` (otra área, inactivo o uno mismo), `body.evaluated_on` (futura), `body.property_id` |
| `PUT` / `DELETE /evaluations/{id}` | quien la hizo o `.manage` | 409 si ya tiene acuse |
| `POST /evaluations/{id}/acknowledge` `{note?}` | `.own` | Solo la persona evaluada; 409 si ya lo dio |
| `GET /evaluations/people` | `.team` o `.manage` | A quién puede evaluar, con `last_evaluated` |
| `GET /evaluation-templates` | `.team` o `.manage` | Formatos de la empresa |
| `POST`, `PUT`, `DELETE /evaluation-templates[/{id}]` | `.manage` | 422 con la posición: `body.definition.sections[0].items[2].label` |
| `GET /evaluation-catalog`, `POST /evaluation-catalog/{key}/adopt` | `.manage` | Plantillas de ARGOS; `adopt` crea la copia (si el nombre existe, "(2)") |

Plantillas (en `BACKEND/internal/modules/evaluations/catalog`; agregar una es agregar un archivo):
`weekly_performance`, `attitude`, `cleaning_quality`, `laundry_quality`. Dan los mismos puntos y
cortes que el papel. El formato de actitud del cliente salta del criterio 2 al 4 y no trae tabla de
resultado: la plantilla tiene 13 criterios y no tiene niveles.

**Para B:**
* **Mis evaluaciones (app):** `GET /evaluations?mine=true`, ficha con `GET /evaluations/{id}` y botón
  "Dar acuse" con nota opcional si `can.acknowledge` (igual que en disciplina). Pintar la ficha con
  su `definition`, no con el formato actual.
* **Evaluar desde la app (después, si se quiere):** el mismo contrato sirve; mientras, el formulario de
  la web funciona en el celular.
* **Notificaciones:** `evaluation.shared` (a la persona: "Tienes una evaluación nueva") y
  `evaluation.acknowledged` (a quien evaluó: "Ana dio acuse de su evaluación"), con
  `EvaluationEvent{Evaluation, RecipientUserIDs}`. No poner el puntaje en el push.

### 4.9 Sugerencias (Persona A; contrato para B)

Una empresa con `tenants.feedback_enabled` ve un botón para decir qué falló o qué cambiaría. Lo prende la plataforma con
`PATCH /platform/tenants/{id} {feedback_enabled}` y llega en `tenant.feedback_enabled` de `/auth/me`.

Tabla (migración `shared/0013_feedback`): `shared.feedback`, con la empresa, la persona y su rol, el título, la descripción,
la pantalla y la ruta, la captura, `activity` (lo que anotó el cliente), `server_log` (lo que falló en el servidor) y el estado.

| Ruta | Quién | Notas |
| --- | --- | --- |
| `POST /feedback` `{title, description, platform?, route?, screen?, viewport?, app_version?, screenshot_file_id?, activity?}` | Cualquier persona de la empresa, también en solo lectura | 201 `{id, created_at}`. Título de 1 a 120 y descripción de 1 a 4000. 403 si la empresa no lo tiene prendido; 429 a partir de 20 por hora y persona |
| `GET /platform/feedback?status=&tenant_id=&cursor=&limit=` | Plataforma | `{items, next_cursor, counts: {new, reviewing, done, dismissed}}` |
| `GET /platform/feedback/{id}` | Plataforma | Agrega `screenshot_url`, `activity`, `server_log`, `user_agent`, `viewport`, `app_version` y `language` |
| `PATCH /platform/feedback/{id}` `{status}` | Plataforma | `new`, `reviewing`, `done` o `dismissed`; queda quién lo cambió |

* **Captura:** se sube antes con `/files/presign-upload` (`module: feedback`, `kind: screenshot`; imagen de hasta 8 MB) y se
  borra a los 90 días. Si no se pudo tomar o subir, la sugerencia se manda igual.
* **`activity`:** de lo más viejo a lo más nuevo, `{at, kind, text, detail?, method?, status?, duration_ms?, request_id?}`. `kind`
  es `nav`, `click`, `http`, `error` o `notice`. Se guardan las últimas 100.
* **`server_log`:** lo agrega la API con las peticiones de esa persona que fallaron en los últimos 15 minutos y su causa. Se
  une a `activity` por `request_id`: el cliente manda su propio `X-Request-Id` en cada petición.

**Para B:** si la app lo usa, que `activity` no lleve lo que la persona escribe ni el cuerpo de las peticiones, y que la captura
tape contraseñas, códigos de acceso y documentos.

## 5. Web (Persona A)

Todo hecho (2026-12-06). Con API real: RRHH, Mantenimiento, Colaboradores y Roles. Con mock
hasta que B publique su parte: la cola del Itinerario y los adjuntos del Chat (mismo contrato).

* **Menú:** sin barra de secciones; lista con íconos dibujados.
* **Itinerario:** la vista "Hoy" es la cola (Por salir · Listas para limpiar · En limpieza ·
  Terminadas) con "Ya salió" (llama a `POST /reservations/{id}/check-out`), "Lista" para tareas
  sin reserva, asignación rápida y número de turno en "Listas"; "Semana" queda como está. El
  tipo de tarea se filtra por las áreas del rol (`tasks.housekeeping`, `tasks.maintenance`).
* **Mantenimiento:** pestaña "Cronograma": siete días desde hoy o el mes, con preventivos
  proyectados (punteados), órdenes con día y la bandeja "Sin programar". Una orden se programa
  con "Programar" o arrastrándola a un día (abre el formulario con ese día: persona, proveedor,
  nota); arrastrarla a la bandeja la saca del cronograma.
* **RRHH:** pestañas "Solicitudes" (bandeja con aprobar y rechazar en la tarjeta, saldo antes y
  después de aprobar, quién más falta esos días, ficha con días corregibles y goce) y "Turnos"
  (cuadro de dos semanas por área; leyenda editable de turnos; rotación por persona con atajos
  5×2, 2-2-2, 4×4 y 24×48 y vista previa de 14 días).
* **RRHH → Turnos, vista "Semana" (2026-12-15, §4.7):** el cuadro como la hoja del cliente
  (una fila por persona agrupada por área, cada día con el color de su nomenclatura, horas y
  días de la semana por persona, "Trabajan" por día). Se arma eligiendo un valor de la
  nomenclatura y pintando celdas (arrastrando, o la columna entera desde el encabezado del día);
  tocar un día abre su ficha (valor, otro horario con atajos de mañana y tarde, nota). "Copiar
  semana anterior". Lo que viene de la rotación o del horario semanal se ve tenue y punteado. La
  vista "2 semanas" sigue para rotaciones.
* **RRHH → Evaluaciones (2026-12-22, §4.8):** lista con el resultado de cada una y, al lado, quién
  lleva más tiempo sin evaluación. Se evalúa en un panel con el puntaje y el nivel en vivo. "Formatos"
  (solo `hr.evaluations.manage`) reúne los de la empresa y las plantillas de ARGOS, que se prueban
  antes de copiarlas; el editor muestra el formulario al lado mientras se arma. La ficha del
  colaborador tiene su pestaña.
* **Colaboradores:** área en la ficha ("Según su rol" al crear).
* **Chat:** adjuntar fotos y videos (botón o pegar), vista previa antes de enviar, fotos y videos
  en la burbuja y visor a pantalla completa.
* **Configuración → Roles:** los permisos nuevos en la matriz.
* **Sugerencias (2026-12-27, §4.9):** botón flotante en las empresas que lo tengan prendido y bandeja en
  `/plataforma/sugerencias`.

## 6. Pruebas

* Matriz de roles: Ama de llaves no ve tareas de mantenimiento ni gestiona incidencias; Jefe de
  mantenimiento no ve limpiezas.
* Aislamiento: solicitudes y cuadro de turnos de otra área responden 404 para `.team`.
* Vacaciones: saldo con y sin año cumplido; tope; cruce de fechas.
* Cambio de turno: flujo completo y efecto en el cuadro.
* Rotación: un ciclo 2×2 y uno de 24×48 cruzando la medianoche.
* Cuadro armado (`TestRosterPlan`): sin permiso 403; ama de llaves en mantenimiento 404; 422 de
  `kind` y turno apagado; una semana con todos los valores; supervisor arma otras áreas; permiso de
  lunes a viernes con asueto y descanso armados cuenta 2 días de vacaciones; `clear` vuelve al
  horario semanal; copiar semana; `roster/me` con `source: plan`; destinatarios de
  `roster.planned`.
* Evaluaciones (`TestEvaluationTemplates`, `TestEvaluationFlow`, `TestEvaluationsStayInTheirTenant`):
  copiar y editar plantillas; alcance por área; nadie se evalúa a sí mismo; las internas dan 404 a la
  persona evaluada; acuse una sola vez y 409 al corregir después; editar un formato no cambia lo
  evaluado. Los cortes de cada plantilla se prueban igual en la API y en la web.
* Cronograma: proyección de planes, vencidos, programar y desprogramar.
* Archivos: tipos y tamaños de chat; un usuario sin chat no puede subir.

## 7. Criterios de aceptación

* El cliente entra como Ama de llaves y solo ve limpiezas; como Jefe de mantenimiento ve el
  cronograma y manda a alguien a una incidencia un día concreto.
* Un colaborador pide vacaciones o un permiso en la app y su jefe de área lo aprueba en la web.
* Dos colaboradores intercambian turno y el cuadro lo refleja.
* Un colaborador con rotación ve sus turnos de las próximas semanas.
* La ama de llaves arma la semana de su área en la web con la misma nomenclatura de su hoja y cada
  colaborador lo ve en "Mis turnos".
* El cliente evalúa con sus cuatro formatos en la web y obtiene los mismos puntos que en papel; el
  colaborador ve la de desempeño semanal en la app y da su acuse.
* Con cuatro salidas en el día, la cola muestra las habitaciones en el orden en que salen los
  huéspedes.
* Fotos y videos se envían y se ven en conversaciones internas y con huéspedes.
