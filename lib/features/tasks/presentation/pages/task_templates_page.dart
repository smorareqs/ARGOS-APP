import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/tasks/data/repositories/tasks_repository.dart';
import 'package:argos_app/features/tasks/models/task_team.dart';
import 'package:argos_app/features/tasks/presentation/providers/task_setup_providers.dart';
import 'package:argos_app/features/tasks/presentation/widgets/agenda_task_card.dart';
import 'package:argos_app/features/tasks/presentation/widgets/checklist_editor.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Plantillas de tareas: usarlas, crearlas y cambiarlas (tasks.templates).
class TaskTemplatesPage extends ConsumerWidget {
  const TaskTemplatesPage({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, TaskTemplate t) async {
    final ok = await showConfirmSheet(
      context,
      title: 'Borrar "${t.name}"',
      message: 'Las tareas ya creadas con ella no cambian.',
      confirmLabel: 'Borrar plantilla',
    );
    if (!ok) return;
    try {
      await ref.read(tasksRepositoryProvider).deleteTemplate(t.id);
      ref.invalidate(taskTemplatesProvider);
      if (context.mounted) showToast(context, 'Plantilla borrada.');
    } catch (e) {
      if (context.mounted) showToast(context, errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(taskTemplatesProvider);
    final session = ref.watch(sessionControllerProvider);
    final canEdit = session is AuthSignedIn && session.session.can('tasks.templates');
    final canUse = session is AuthSignedIn && session.session.can('tasks.manage');
    return FormScaffold(
      title: 'Plantillas de tareas',
      subtitle: 'Las tareas de siempre, ya armadas con su equipo, su checklist y sus fotos.',
      onBack: () => context.pop(),
      footer: canEdit
          ? PrimaryButton(label: 'Nueva plantilla', onPressed: () => context.push('/task-templates/edit'))
          : null,
      children: [
        if (templates.hasError && !templates.hasValue)
          ErrorState(message: errorMessage(templates.error!), onRetry: () => ref.invalidate(taskTemplatesProvider))
        else if (!templates.hasValue)
          const Skeleton(width: double.infinity, height: 110, radius: CustomDimensions.radiusCard)
        else if (templates.requireValue.isEmpty)
          const EmptyState(
            icon: CustomIcons.activities,
            title: 'Aún no hay plantillas',
            message: 'Crea una aquí, o guarda una tarea nueva como plantilla.',
          )
        else
          for (final t in templates.requireValue) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      taskTypeTile(t.type),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.name, style: CustomTypography.cardTitle),
                            const SizedBox(height: 2),
                            Text('${t.type.label} · ${t.start} – ${t.end}', style: CustomTypography.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    [
                      t.items.length == 1 ? '1 punto' : '${t.items.length} puntos',
                      if (t.photoItems > 0) '${t.photoItems} con foto',
                      if (t.assigneeId != null) 'equipo de ${t.helpers.length + 1}',
                      if (t.timesUsed > 0) t.timesUsed == 1 ? 'usada 1 vez' : 'usada ${t.timesUsed} veces',
                    ].join(' · '),
                    style: CustomTypography.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (canUse)
                        TertiaryButton(
                          label: 'Usar',
                          isExpanded: false,
                          onPressed: () => context.push('/tasks/new', extra: t),
                        ),
                      if (canEdit) ...[
                        TertiaryButton(
                          label: 'Editar',
                          isExpanded: false,
                          onPressed: () => context.push('/task-templates/edit', extra: t),
                        ),
                        TertiaryButton(
                          label: 'Borrar',
                          isExpanded: false,
                          onPressed: () => _delete(context, ref, t),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

/// Checklists de las propiedades: qué se revisa en cada limpieza y qué puntos
/// piden foto (properties.manage).
class ChecklistsPage extends ConsumerWidget {
  const ChecklistsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(checklistTemplatesProvider);
    return FormScaffold(
      title: 'Checklists de limpieza',
      subtitle: 'Lo que se revisa en cada propiedad y qué puntos piden foto. Los cambios valen para las tareas nuevas.',
      onBack: () => context.pop(),
      footer: PrimaryButton(label: 'Nuevo checklist', onPressed: () => context.push('/checklists/edit')),
      children: [
        if (list.hasError && !list.hasValue)
          ErrorState(message: errorMessage(list.error!), onRetry: () => ref.invalidate(checklistTemplatesProvider))
        else if (!list.hasValue)
          const Skeleton(width: double.infinity, height: 72, radius: CustomDimensions.radiusCard)
        else if (list.requireValue.isEmpty)
          const EmptyState(icon: CustomIcons.activities, title: 'Aún no hay checklists')
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final c in list.requireValue)
                  AppListTile(
                    icon: CustomIcons.activities,
                    title: c.name,
                    subtitle: [
                      if (c.isDefault) 'Por defecto',
                      '${c.items.length} puntos',
                      '${c.items.where((i) => i.photo != PhotoRule.none).length} con foto',
                      c.propertiesCount == 1 ? '1 propiedad' : '${c.propertiesCount} propiedades',
                    ].join(' · '),
                    onTap: () => context.push('/checklists/edit', extra: c),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Editar un checklist de propiedad, o ajustar el de una tarea sin iniciar
/// ([taskId]).
class ChecklistEditPage extends ConsumerStatefulWidget {
  const ChecklistEditPage({super.key, this.checklist, this.taskId, this.items = const []});

  final ChecklistTemplate? checklist;
  final String? taskId;
  final List<DraftItem> items;

  @override
  ConsumerState<ChecklistEditPage> createState() => _ChecklistEditPageState();
}

class _ChecklistEditPageState extends ConsumerState<ChecklistEditPage> {
  late final _name = TextEditingController(text: widget.checklist?.name);
  late var _items = widget.checklist?.items ?? widget.items;
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(tasksRepositoryProvider);
      if (widget.taskId != null) {
        await repo.setChecklist(widget.taskId!, _items);
      } else {
        await repo.saveChecklist(widget.checklist?.id, name: _name.text.trim(), items: _items);
        ref.invalidate(checklistTemplatesProvider);
      }
      if (!mounted) return;
      showToast(context, 'Checklist guardado.');
      context.pop();
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final forTask = widget.taskId != null;
    final ready = forTask || (_name.text.trim().length >= 2 && _items.isNotEmpty);
    return FormScaffold(
      title: forTask ? 'Checklist de la tarea' : (widget.checklist == null ? 'Nuevo checklist' : 'Editar checklist'),
      subtitle: 'Toca un punto para decidir si pide foto de antes y después, una foto o ninguna.',
      onBack: () => context.pop(),
      footer: PrimaryButton(
        label: 'Guardar checklist',
        isLoading: _saving,
        onPressed: ready && !_saving ? _save : null,
      ),
      children: [
        if (!forTask) ...[
          LabeledField(
            label: 'Nombre',
            field: AppTextField(
              controller: _name,
              hintText: 'Ej.: Apartamento de 2 habitaciones',
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 20),
        ],
        ChecklistEditor(items: _items, onChanged: (items) => setState(() => _items = items)),
      ],
    );
  }
}
