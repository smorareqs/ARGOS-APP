# Fase 8 · Configuración por el administrador

Todo lo configurable de la app lo cambia un administrador, que puede dar cada parte a otros roles.

## 1. Roles y permisos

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

## 2. Configuración por partes

`GET/PATCH /tenants/{id}/settings` pide el permiso de lo que se cambia; si el cambio mezcla partes, todos.

| Parte | Permiso | App | Web |
|---|---|---|---|
| Colores y logos | `settings.appearance` | Más → Configuración → Colores de la app (el logo, en la web) | Marca |
| Sonido de los avisos | `settings.notifications` | Sonido de los avisos | Avisos |
| Horarios, tolerancia, instrucciones, datos | `tenant.settings` | Horarios y reglas | Empresa |
| Roles y permisos | `roles.manage` | Roles y permisos | Roles y permisos |

Cada parte muestra "Lo puede cambiar: …" con los roles que tienen su permiso. Para sumar una parte en la app
basta una fila en `settingSections` (`settings_page.dart`), su ruta y su permiso en `settingPermissions`.

En la app los colores salen de `CustomColors`, que ya no es `const`: `applyBrand()` cambia la paleta y
`ArgosApp` redibuja todo. Los colores de estado (éxito, aviso, error) no cambian. Al cerrar sesión vuelven los
de ARGOS. Donde se ve la marca de la empresa va "Con tecnología de ARGOS".

## 3. Sonido de los avisos

- Claves: `argos`, `brisa`, `campana`, `gota`, `system` (el del teléfono) y `silent`. Los archivos están en
  `android/app/src/main/res/raw`, `ios/Runner/Sounds` y `WEB/public/sounds`: agregar uno exige publicar una
  versión de la app.
- Android usa **un canal por sonido** (`argos_<clave>`; `system` usa `argos_default`), porque el sonido de un
  canal no se puede cambiar después de creado. iOS recibe `<clave>.wav`.
- La empresa elige el sonido (`notification_sound`) y si cada persona puede poner otro
  (`notification_sound_personal`, apagado de fábrica). El de la persona: `GET/PUT /notifications/sound`.
- `/auth/me` trae `tenant.notification_sound` ya resuelto. Con la app abierta lo toca la app (canal
  `argos/sound`); cerrada, el push.

## 4. Cambios al momento

Al cambiar un rol, los colores o el sonido, el servidor manda `session.changed` por `/ws` a quienes les toca, y
la app vuelve a leer `/auth/me`. La web lo toma al recargar.

## 5. Publicar

Migración `shared/0008_role_overrides_sound`; `argos migrate up` además sincroniza los roles.
