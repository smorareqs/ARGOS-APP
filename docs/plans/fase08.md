# Fase 8 · Pedidos del cliente (2026-12-22)

Cada tema tiene su sección. Quien haga otro tema de esta fase agrega la suya aquí.

## Tareas en equipo, fotos por punto y plantillas `[B]`

### Reglas

* `tasks.assigned_to` es el **encargado general**. Nómina, métricas y custodia siguen contando la
  tarea solo para esa persona.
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
