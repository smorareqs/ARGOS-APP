import 'package:argos_app/features/tasks/models/task_summary.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Etiqueta y variante del estado de una tarea, iguales en lista y detalle.
(String, StatusBadgeVariant) taskStatusBadge(TaskSummary task) {
  if (task.showsLate) return ('Retrasada', StatusBadgeVariant.incident);
  return switch (task.status) {
    TaskStatus.pending => ('Pendiente', StatusBadgeVariant.pending),
    TaskStatus.inProgress => ('En progreso', StatusBadgeVariant.inProgress),
    TaskStatus.done => ('Terminada', StatusBadgeVariant.operative),
    TaskStatus.validated => ('Validada', StatusBadgeVariant.operative),
    TaskStatus.returned => ('Devuelta', StatusBadgeVariant.incident),
    TaskStatus.cancelled => ('Cancelada', StatusBadgeVariant.pending),
  };
}

IconData taskTypeIcon(TaskType type) => switch (type) {
  TaskType.checkoutCleaning => CustomIcons.cleaning,
  TaskType.deepCleaning => Icons.home_work_outlined,
  TaskType.touchUp => Icons.bed_outlined,
  TaskType.inspection => CustomIcons.inspection,
  TaskType.maintenance => CustomIcons.maintenance,
};

/// Color de cada tipo, el mismo del itinerario de la web (`TYPE_META`), para
/// distinguir de un vistazo qué es cada tarea.
Tint taskTypeTint(TaskType type) => switch (type) {
  TaskType.checkoutCleaning => CustomTints.clay,
  TaskType.deepCleaning => CustomTints.sage,
  TaskType.touchUp => CustomTints.honey,
  TaskType.inspection => CustomTints.sky,
  TaskType.maintenance => CustomTints.rust,
};

/// Mosaico con volumen del tipo de tarea.
Widget taskTypeTile(TaskType type, {double size = 44}) =>
    ObjectTile(icon: taskTypeIcon(type), tint: taskTypeTint(type), size: size);

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// [TaskCard] del design system con los datos de una tarea de la agenda.
class AgendaTaskCard extends StatelessWidget {
  const AgendaTaskCard({
    super.key,
    required this.task,
    this.onTap,
    this.unsynced = false,
    this.showAssignee = false,
  });

  final TaskSummary task;
  final VoidCallback? onTap;

  /// Tiene cambios guardados en el teléfono que aún no llegan al servidor.
  final bool unsynced;

  /// Muestra a quién está asignada (vista de equipo).
  final bool showAssignee;

  @override
  Widget build(BuildContext context) {
    final (label, variant) = taskStatusBadge(task);
    final finished = task.status.isFinished;
    final window = task.windowLabel;
    return Semantics(
      button: onTap != null,
      label: '${task.property.name}, ${task.label}, $label'
          '${window == null ? '' : ', $window'}',
      child: ExcludeSemantics(
        child: TaskCard(
          title: task.property.name,
          address: '${task.property.code} · ${task.property.address}',
          statusLabel: label,
          statusVariant: variant,
          meta: [
            if (window != null) TaskMeta(icon: CustomIcons.time, label: window),
            TaskMeta(icon: taskTypeIcon(task.type), label: task.label),
            if (showAssignee)
              TaskMeta(icon: CustomIcons.person, label: task.assigneeName ?? 'Sin asignar'),
            if (task.helpers.isNotEmpty)
              TaskMeta(icon: CustomIcons.team, label: 'Equipo de ${task.helpers.length + 1}'),
            if (unsynced) const TaskMeta(icon: CustomIcons.uploadQueued, label: 'Por enviar'),
          ],
          checklistDone: task.status == TaskStatus.inProgress || task.status == TaskStatus.returned
              ? task.checklistDone
              : null,
          checklistTotal: task.status == TaskStatus.inProgress || task.status == TaskStatus.returned
              ? task.checklistTotal
              : null,
          incident: task.showsLate && task.windowStart != null
              ? (task.status == TaskStatus.pending
                    ? 'Debió iniciar a las ${task.windowStart}'
                    : 'Debió terminar a las ${task.windowEnd}')
              : null,
          completedNote: finished && unsynced
              ? 'Lista para cerrar · se envía al reconectar'
              : finished && task.finishedAt != null
              ? '${task.status == TaskStatus.validated ? 'Validada' : 'Terminada'} a las ${hhmm(task.finishedAt!)}'
              : null,
          accented: task.status == TaskStatus.inProgress,
          completed: finished,
          leading: taskTypeTile(task.type),
          onTap: onTap,
        ),
      ),
    );
  }
}
