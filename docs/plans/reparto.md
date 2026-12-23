# ARGOS — Reparto del trabajo entre dos personas

> Objetivo: que Persona A y Persona B avancen en paralelo sin tocar los mismos archivos
> ni esperarse. El reparto es por **módulo**, no por repositorio: cada carpeta del
> backend tiene un solo dueño, la web es de A y la app es de B. Los puntos de contacto
> se resuelven con contratos de API publicados antes de construir y con un orden fijo
> para las migraciones.

## 1. Perfil de cada persona

| | Persona A · "Núcleo y web" | Persona B · "Campo y app" |
| --- | --- | --- |
| Repos | BACKEND (núcleo y módulos administrativos) + WEB | APP + BACKEND (módulos que consume la app) |
| Enfoque | Seguridad, multi-tenant, datos maestros, reservas, nómina, portal de administración | Ejecución en campo, offline, cámara, notificaciones, huésped, seguridad, chat |
| Es dueña de | `internal/core/*`, `internal/api/dependencies.go`, `migrations/shared/*`, `internal/testutil/*`, todo `WEB/` | todo `APP/` (incluido `packages/design_system`), worker y handlers de jobs de sus módulos |

## 2. Mapa de propiedad de archivos (evita colisiones)

### BACKEND

| Ruta | Dueño | Regla para el otro |
| --- | --- | --- |
| `internal/core/` (config, database, migrate, security, storage, mail, jobs, notifications base) | A | B abre PR pequeño y A revisa el mismo día |
| `internal/api/dependencies.go`, `internal/api/errors.go` | A | ídem |
| `internal/api/v1/router.go` | compartido | solo se **agregan líneas** `register<Módulo>`; una línea por módulo; nunca reordenar |
| `internal/app/services.go` | compartido | solo se agregan el campo y la línea de construcción de cada módulo |
| `internal/modules/<módulo>/` y `internal/api/v1/<módulo>.go` | dueño del módulo (tabla §4) | el otro no edita; si necesita algo, lo pide por issue o PR |
| `migrations/shared/` | A | B nunca crea migraciones shared |
| `migrations/tenant/` | quien es dueño de las tablas | numeración fija (§5); B genera la suya solo después de que la de A de la misma fase esté en `main` |
| `cmd/argos/worker.go` y `internal/core/jobs/registry.go` | A crea la infraestructura; ambos registran handlers | el registro de handlers es append-only |
| `internal/testutil/` | A | utilidades nuevas: B las propone en PR |
| `*_test.go` dentro de cada módulo | dueño del módulo | — |
| `cmd/argos/seed.go` | A la estructura; cada uno la sección de sus módulos | funciones `seed<Módulo>()` separadas |
| `README.md`, `docs/ARCHITECTURE.md` | A | B agrega secciones de sus módulos al final |

### WEB
Todo es de A. B no toca el repo.

### APP
Todo es de B, incluido `packages/design_system`. A no toca el repo.

### Documentación (`APP/docs/plans`)
`avance.md` lo escriben ambos: cada uno agrega sus líneas bajo la fecha, con prefijo
`[A]` o `[B]`. Nunca reescribir líneas del otro. Los `fase0N.md` se modifican solo por
acuerdo y quien lo modifica lo anota en avance.md.

## 3. Reglas de trabajo en paralelo

1. **Contrato antes que código.** Cuando un módulo de una persona será consumido por la
   otra (la web de A consume `tasks` de B; la app de B consume `properties` de A), el
   dueño publica primero los DTOs (`schemas.go`) y el listado de endpoints; el OpenAPI
   se genera de ellos en `/api/v1/openapi.json` (ya están en
   cada `fase0N.md`; si algo cambia, se actualiza el documento en el mismo PR). El
   consumidor construye contra un mock hasta que el endpoint real esté en `main`.
   * Web: `*-api.service.ts` con implementación mock detrás de una bandera de entorno.
   * App: `MockRemoteDataSource` por feature, activada por `--dart-define=ARGOS_MOCK=true`.
2. **La migración de A va primero en cada fase.** Es el primer PR de la fase; B fusiona
   la suya (número siguiente) cuando la de A ya está en `main`. El migrador se detiene si
   una versión queda detrás de otra ya aplicada, así que nunca se fusiona fuera de orden.
3. **Ramas cortas.** `feat/f<fase>-<módulo>` desde `main`, PR de menos de 500 líneas
   cuando se pueda, rebase diario sobre `main`. La rama `dev/sebas` actual se fusiona a
   `main` al iniciar la fase 1.
4. **Revisión cruzada obligatoria** en cualquier PR que toque archivos compartidos
   (router, services.go, testutil, core, seed). En el resto, revisión opcional pero el otro
   debe poder leerlo.
5. **Hito de integración por fase.** Cada fase tiene un punto donde ambos conectan
   (tabla §4). Antes del hito cada uno prueba con mocks; después, con el backend real en
   `docker compose`. El hito se marca en avance.md.
6. **Seed compartido.** Cada uno mantiene la semilla de sus módulos para que el otro
   pueda probar con datos reales sin pedirle nada.
7. **Si uno termina antes**, toma el primer ítem de la lista "Si sobra tiempo" de su
   columna en §4; nunca empieza a tocar módulos del otro.

## 4. Reparto por fase

### Fase 1 — Fundaciones

| | Persona A | Persona B |
| --- | --- | --- |
| Backend | Todo el backend de la fase (el migrador `shared`/`tenant` ya existe desde la migración a Go): `shared/0002_identity`, `tenant/0001_tenant_base`, módulo `authz` (permisos, roles, membresías), módulo `auth` (login, refresh, TOTP, invitaciones, reset, sesiones), `tenants` (provisioning, settings, platform), `core/storage` (S3), `core/jobs` (cola y worker), `core/mail` (SES), `files` (presign, confirm), pruebas de aislamiento §3.10, `argos seed demo-tenant`, CI | Nada (ver "arranque") |
| Frontend | WEB: `core/auth`, interceptor, guards, directiva `*argosCan`, W-A1–W-A5, main-layout con sidebar por permisos, W-O1 (parcial), W-O2, W-O3 (permission-matrix), W-P1, W-P4 | APP: eliminar login MD5, `AuthRemoteDataSource`, interceptor con refresh único, `SecureStorageService` nuevo, `device_id`, biometría y PIN, A1–A10, B17, B18, TabScaffold y shell por rol con pestañas vacías, `session_cache` en Drift, `MockRemoteDataSource` de auth |
| Arranque de B mientras A construye el backend | — | 1) Componentes nuevos del design system de fases 1 y 2 (IconButton, PinField, OtpField, Avatar, Skeleton, Toggle, Stepper, Checkbox grande, PhotoThumb, OfflineBar, ListTile, EmptyState, ErrorState, ConfirmSheet, SearchField, FilterChips, ChecklistItemRow, PhotoGrid, BeforeAfterPair, QuantityRow, TimelineItem, FormScaffold, DetailScaffold, SheetScaffold). 2) Cámara integrada con compresión y marca de agua. 3) Cola local `pending_uploads` en Drift con reintento (`workmanager`). 4) Pantallas de acceso contra el mock |
| Hito de integración | A entrega `docker compose up` con auth funcionando y seed `demo-tenant`; B conecta A2–A8 y B17–B18 al backend real | |
| Si sobra tiempo | Empezar `tenant/0002_properties` | Pantalla B1 con datos mock según ficha |

### Fase 2 — Operación

| | Persona A | Persona B |
| --- | --- | --- |
| Migración tenant | `0002_properties`: buildings, properties, property_owners, property_assignments, employees, employee_schedules, checklist_templates, checklist_template_items | `0003_tasks_inventory`: tasks, task_checklist_items, task_events, task_consumptions, warehouses, inventory_items, inventory_stock, inventory_movements, employee_custody, inventory_discrepancies, restock_requests |
| Módulos backend | `properties` (edificios, propiedades, acceso cifrado, propietarios, asignaciones), `employees` (perfil, horario), `checklists`, `audit` (servicio de bitácora que todos usan), `ScopeResolver` en `authz`, `sync` (`GET /sync/bootstrap`) | `tasks` (crear, asignar, reprogramar, iniciar, checklist, consumos, cierre con conciliación, validar, eventos, job `mark_late_tasks`), `inventory` (todo), handlers de jobs de sus módulos |
| Frontend | WEB: W-B1 (parcial), W-C1–W-C4, W-D1–W-D2 (sin RRHH), W-E1–W-E4, W-F1–W-F6, W-N1, componentes data-table, detail-drawer, week-calendar, checklist-editor, file-uploader, user-picker | APP: B1–B11, C1–C3, C11, E1–E2 (limpiezas), modo sin conexión completo, sync real |
| Dependencias cruzadas | La web de itinerario e inventario consume `tasks` e `inventory` de B (contrato en fase02 §4) | La app consume `properties`, `sync` y `audit` de A |
| Hito de integración | Migración `0002` en `main` como primer PR de la fase → B genera `0003`. Hito final: flujo F2 completo (crear tarea en web, ejecutar y cerrar en app, validar en web) | |
| Si sobra tiempo | `0004_maintenance` | Escáner de código de barras en B10 |

### Fase 3 — Mantenimiento y notificaciones

| | Persona A | Persona B |
| --- | --- | --- |
| Migración tenant | `0004_maintenance`: vendors, assets, maintenance_plans, maintenance_tickets, ticket_events, alerts | `0005_notifications`: notifications, notification_preferences |
| Módulos backend | `maintenance` (vendors, assets, planes, tickets, job `maintenance_due`, `low_stock`), `alerts` (crear/reconocer/resolver, integraciones con tasks e inventory por eventos) | `notifications` (`NotificationService`, handlers `send_push` con FCM y `send_email` usando `core/mail` de A, preferencias, `POST /devices`), `realtime` (`WS /ws` con LISTEN/NOTIFY), enganche de todos los eventos de fases 2 y 3 (tabla fase03 §4) |
| Frontend | WEB: W-G1–W-G5, W-L1, notification-tray y campana (consume API de B), W-B1 completo | APP: B12–B14, B16, C4, F7 (contrato), `firebase_messaging`, deep links desde push |
| Hito de integración | Un ticket creado en app aparece en kanban web; una alerta de retraso llega por push al supervisor | |
| Si sobra tiempo | `0006_reservations` | Resumen diario por correo para admin |

### Fase 4 — Reservas y hospitalidad

| | Persona A | Persona B |
| --- | --- | --- |
| Migración tenant | `0006_reservations`: booking_channels, property_ical_feeds, guests, reservations, reservation_guests, reservation_events, deposit_transactions, inspections, inspection_findings; FK `tasks.reservation_id` y `maintenance_tickets.reported_by_guest_id` | `0007_guest_parking_areas`: guest_access_tokens, security_alarms, parking_spots, parking_assignments, shared_areas, shared_area_bookings |
| Módulos backend | `reservations` (canales, reservas, confirmar/cancelar/check-in/check-out, correo al huésped, generación de tarea de limpieza, job `ical_sync`), `guests` (registro, documentos con retención 90 días, job `retention_cleanup`), `deposits`, `inspections`, contrato de `POST /public/reservations` | `guest_access` (`POST /guest/auth`, principal `guest`, endpoints `/guest/*`), `security` (tablero, alarmas, job que programa y dispara alarmas a partir del evento de confirmación de A), `parking`, `shared_areas` (reserva con bloqueo y capacidad) |
| Frontend | WEB: W-H1–W-H6, W-I1–W-I2, W-O1 (reservas y alarmas), occupancy-calendar | APP: A9, C5–C10 (check-in, registro y captura de DPI, depósito, inspección), D1–D3, E2 (reservas), F1–F7, F9, DocumentCapture |
| Dependencias cruzadas | A emite un evento de dominio `reservation.confirmed` / `.cancelled` / `.checked_out` (job) que B consume para alarmas y tokens de huésped | B consume `reservations` y `guests` de A en la app |
| Hito de integración | Flujo F4 (check-in en app sobre reserva creada en web) y F5 (alarma a seguridad) y F6 (huésped reserva área) | |
| Si sobra tiempo | `0008_payroll` | Búsqueda por placa en D1 |

### Fase 5 — RRHH y métricas

| | Persona A | Persona B |
| --- | --- | --- |
| Migración tenant | `0008_payroll`: payroll_settings, payroll_periods, payroll_entries, disciplinary_actions | `0009_attendance_metrics`: attendance_records, performance_snapshots, goals, incentive_awards |
| Módulos backend | `payroll` (cómputo por esquema, Bono 14, aguinaldo, IGSS, estados, Excel con excelize, boleta PDF), `disciplinary` | `attendance` (marcaje, cierre automático, correcciones), `metrics` (job `performance_snapshot`, endpoints me/team/all/properties), `incentives` (metas, evaluación, aprobación) |
| Frontend | WEB: W-D2 (pestañas RRHH), W-J1–W-J5, W-K1–W-K2, payroll-grid | APP: B15, B19–B21, C1 (asistencia), E3, PayslipViewer, ClockButton |
| Dependencias cruzadas | `payroll.compute` lee `attendance_records` y `incentive_awards` de B (solo lectura por repositorio propio) | — |
| Hito de integración | Flujo F7: marcajes de app reflejados en nómina web; boleta visible en app | |
| Si sobra tiempo | Exportar CSV de asistencia | Gráfico de tendencia en B19 |

### Fase 6 — Chat, facturación, integraciones y cierre

| | Persona A | Persona B |
| --- | --- | --- |
| Migraciones | `shared/0005_billing`: plans, subscriptions, invoices, payments, payment_events, api_keys | `tenant/0010_chat_locks`: conversations, conversation_participants, messages, lock_devices, lock_access_codes |
| Módulos backend | `billing` (`PaymentProvider`, `FakeProvider`, job `billing_cycle`, modo solo lectura 402 en `dependencies.go`, webhooks), `api_keys` + `public` (`POST /public/reservations` real), generador de pruebas de aislamiento por endpoint, rate limiting, `/health/ready` | `chat` (conversaciones, mensajes, WS, push de mensajes, creación automática para huéspedes), `locks` (`LockProvider`, `FakeLockProvider`, jobs `lock_provision` y `lock_revoke`), jobs de retención completos y observabilidad del worker |
| Frontend | WEB: W-M1 (chat-panel, consume API de B), W-O4, W-P2–W-P3, guía de operación | APP: B22–B23, F8, código de cerradura en F1 |
| Hito de integración | Chat huésped ↔ web en tiempo real; tenant suspendido en solo lectura en app y web | |
| Cierre | A: OpenAPI exportado, README de backend y web | B: README de app, pruebas de aislamiento de la app (rol equivocado no ve pestañas) |

### Fase 7 — Ajustes tras la demo con el cliente (2026-12-04)

| | Persona A | Persona B |
| --- | --- | --- |
| Migraciones | `shared/0006_task_areas`, `tenant/0011_hr_rotations_requests`, `tenant/0013_roster_plan` (cuadro armado, 2026-12-15), `tenant/0014_evaluations` (2026-12-22) | `task_queue_chat_media` (ver §5) |
| Módulos backend | `authz` (roles Ama de llaves y Jefe de mantenimiento, permisos por área), `employees` (área, turnos, rotaciones, cuadro), `hr_requests` (nuevo: vacaciones, permisos, cambio de turno), `maintenance` (cronograma), `reservations` (marcar salida), `files` (`chat/photo`, `chat/video`), `evaluations` (nuevo) | `tasks` (área en el alcance, cola por orden de salida), `chat` (adjuntos), `notifications` (eventos de solicitudes, `roster.planned` y `evaluation.*`) |
| Frontend | WEB: menú, Itinerario "Hoy", Cronograma, Solicitudes, Turnos, Evaluaciones, adjuntos del chat | APP: cola y "Tomar la siguiente", "Ya salió", Mis turnos, Mis solicitudes, Mis evaluaciones, adjuntos del chat, inicio por rol |
| Hito de integración | Salida marcada en web → habitación en la cola de la app; cambio de turno pedido en app → aprobado en web; video de la app visible en la web | |

Detalle y contratos en [fase07.md](fase07.md).

## 5. Numeración fija de migraciones

| Entorno | Revisión | Dueño | Fase |
| --- | --- | --- | --- |
| shared | `0002_identity` | A | 1 |
| shared | `0003_role_scope` | A | 2 |
| shared | `0004_btree_gist` | A | 4 |
| shared | `0005_billing` | A | 6 |
| tenant | `0001_tenant_base` | A | 1 |
| tenant | `0002_properties` | A | 2 |
| tenant | `0003_tasks_inventory` | B | 2 |
| tenant | `0004_maintenance` | A | 3 |
| tenant | `0005_notifications` | B | 3 |
| tenant | `0006_reservations` | A | 4 |
| tenant | `0007_guest_parking_areas` | B | 4 |
| tenant | `0008_payroll` | A | 5 |
| tenant | `0009_attendance_metrics` | B | 5 |
| tenant | `0010_chat_locks` | B | 6 |
| shared | `0006_task_areas` | A | 7 |
| shared | `0007_plan_prices_optional` | A | 7 |
| tenant | `0011_hr_rotations_requests` | A | 7 |
| tenant | `0015_task_queue_chat_media` (antes `0012`; ver abajo) | B | 7 |
| tenant | `0013_roster_plan` | A | 7 |
| tenant | `0014_evaluations` | A | 7 |
| tenant | `0016_task_teams` | B | 8 |
| tenant | `0020_task_work_times` | B | 8 |
| tenant | `0018_attendance_justifications` | B | 7 |
| tenant | `0021_attendance_breaks` (después de la 0019 de permisos y la 0020 de tareas) | B | 8 |
| shared | `0008_role_overrides_sound` (de B, a petición de Chris; toca `roles` y `memberships`) | B | 8 |

Las migraciones se aplican por número: cada migración de B de una fase va después de la
de A de la misma fase (o de la anterior de B si A no tiene en esa fase, como en la 6) y
se fusiona cuando esa ya está en `main`. Si alguien necesita una columna
en una tabla del otro (ej. `tasks.reservation_id`), la agrega **el dueño de la tabla**
en su propia migración de la fase, a petición del otro.

**0013 antes que 0012 (fase 7).** La `0013_roster_plan` de A llegó antes que la `0012` de B, y
el migrador no aplica una versión menor que la última aplicada (falla con "no esta aplicada pero
ya hay una posterior"). En una base que ya corrió la 0013 sin la 0012: `argos migrate tenant down
-tenant all` una vez (revierte la 0013 y borra los días armados) y luego `argos migrate tenant up`
(aplica 0012 y 0013). En bases nuevas no pasa nada.

**Producción ya tiene la 0013 (2026-12-21).** Ahí no se puede revertir sin borrar los días armados:
la `task_queue_chat_media` de B debe publicarse con un número nuevo, no como `0012`.

**La 0014 la tomó `evaluations` (2026-12-22).** Estaba apartada para B, pero su migración aún no
existe en `dev-chris`. La de B pasa a ser la `0015`. Si B publica la suya primero, se cambian los
números: la que llega antes a `main` se queda con la 0014, porque el migrador no aplica un número
menor que el último aplicado.

**La 0015 va antes que la 0016 o cambia de número (2026-12-23).** La `0016_task_teams` y las siguientes
ya están en `dev-chris`; si se despliegan antes de que exista la `0015`, esta debe publicarse con un
número mayor que el último aplicado.

## 6. Módulos backend por dueño (resumen)

| Persona A | Persona B |
| --- | --- |
| core, authz, auth, tenants, files, audit, properties, employees, checklists, sync, maintenance, alerts, reservations, guests, deposits, inspections, payroll, disciplinary, hr_requests, evaluations, billing, api_keys, public | tasks, inventory, notifications, realtime, guest_access, security, parking, shared_areas, attendance, metrics, incentives, chat, locks |

## 7. Ritual mínimo

* Cada mañana: `git pull --rebase` en los tres repos y leer los PR abiertos del otro.
* Cada vez que se cierra un ítem: una línea en avance.md con `[A]` o `[B]`.
* Al llegar a un hito de integración: sesión conjunta de una hora con `docker compose`
  levantado, ambos flujos probados y avance.md actualizado con "Hito fase N alcanzado".
* Cualquier cambio a un contrato ya publicado se avisa antes de fusionar y se actualiza
  el `fase0N.md`.
