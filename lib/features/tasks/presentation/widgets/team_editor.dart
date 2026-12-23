import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/tasks/data/repositories/tasks_repository.dart';
import 'package:argos_app/features/tasks/models/task_detail.dart';
import 'package:argos_app/features/tasks/models/task_team.dart';
import 'package:argos_app/features/tasks/presentation/providers/task_setup_providers.dart';
import 'package:argos_app/features/tickets/presentation/widgets/picker_field.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Subempleados de una tarea, cada uno con sus áreas.
class TeamEditor extends StatelessWidget {
  const TeamEditor({
    super.key,
    required this.leadId,
    required this.helpers,
    required this.people,
    required this.sections,
    required this.onChanged,
    this.propertyId,
  });

  /// Encargado general: sin él no hay equipo.
  final String? leadId;
  final List<TaskHelper> helpers;
  final List<TaskAssignee> people;

  /// Áreas del checklist, para repartirlas con un toque.
  final List<String> sections;
  final String? propertyId;
  final ValueChanged<List<TaskHelper>> onChanged;

  Future<void> _add(BuildContext context) async {
    final busy = {leadId, for (final h in helpers) h.userId};
    final free = [
      for (final p in people)
        if (!busy.contains(p.id) && (propertyId == null || p.covers(propertyId!))) p,
    ];
    if (free.isEmpty) {
      showToast(context, 'No hay más personas con esta propiedad asignada.');
      return;
    }
    final picked = await showOptionSheet<TaskAssignee>(
      context,
      title: 'Agregar subempleado',
      options: free,
      label: (p) => p.name,
      subtitle: (p) => p.role,
      searchable: free.length > 8,
    );
    final person = picked?.value;
    if (person == null || !context.mounted) return;
    final areas = await _askAreas(context, person.name, const []);
    onChanged([...helpers, TaskHelper(userId: person.id, name: person.name, areas: areas ?? const [])]);
  }

  Future<List<String>?> _askAreas(BuildContext context, String name, List<String> current) => showArgosSheet<List<String>>(
    context,
    builder: (_) => _AreasSheet(name: name, sections: sections, selected: current),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, h) in helpers.indexed) ...[
          AppCard(
            padding: EdgeInsets.zero,
            child: AppListTile(
              leading: Avatar(name: h.name, size: 36),
              title: h.name,
              subtitle: h.areas.isEmpty ? 'Toda la tarea · toca para darle un área' : h.areas.join(', '),
              trailing: IconButton(
                tooltip: 'Quitar a ${h.name}',
                icon: Icon(CustomIcons.close, size: 20, color: CustomColors.textMuted),
                onPressed: () => onChanged([...helpers]..removeAt(i)),
              ),
              onTap: () async {
                final areas = await _askAreas(context, h.name, h.areas);
                if (areas != null) onChanged([...helpers]..[i] = h.copyWith(areas: areas));
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
        SecondaryButton(
          label: 'Agregar subempleado',
          onPressed: leadId == null ? null : () => _add(context),
        ),
        if (leadId == null) ...[
          const SizedBox(height: 8),
          Text('Elige primero al encargado general.', style: CustomTypography.bodySmall),
        ],
      ],
    );
  }
}

/// Áreas de una persona: las del checklist o una escrita a mano.
class _AreasSheet extends StatefulWidget {
  const _AreasSheet({required this.name, required this.sections, required this.selected});

  final String name;
  final List<String> sections;
  final List<String> selected;

  @override
  State<_AreasSheet> createState() => _AreasSheetState();
}

class _AreasSheetState extends State<_AreasSheet> {
  late final _selected = [...widget.selected];
  final _other = TextEditingController();

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  void _addOther() {
    final text = _other.text.trim();
    if (text.isEmpty) return;
    setState(() {
      if (!_selected.any((a) => a.toLowerCase() == text.toLowerCase())) _selected.add(text);
      _other.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final options = {...widget.sections, ..._selected};
    return SheetScaffold(
      title: 'Área de ${widget.name}',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Verá primero sus áreas y solo marcará esos puntos. Sin área, ayuda en toda la tarea.',
              style: CustomTypography.bodySmall,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final a in options)
                  FilterChip(
                    label: Text(a),
                    selected: _selected.contains(a),
                    onSelected: (on) => setState(() => on ? _selected.add(a) : _selected.remove(a)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            AppTextField(
              controller: _other,
              hintText: 'Otra área, p. ej.: Terraza',
              suffixIcon: IconButton(
                tooltip: 'Agregar área',
                icon: Icon(CustomIcons.add, color: CustomColors.primary),
                onPressed: _addOther,
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Listo',
              onPressed: () {
                _addOther();
                Navigator.of(context).pop(_selected);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Hoja para cambiar los subempleados de una tarea ya creada.
Future<void> showTeamSheet(BuildContext context, TaskDetail task) =>
    showArgosSheet<void>(context, builder: (_) => _TeamSheet(task: task));

class _TeamSheet extends ConsumerStatefulWidget {
  const _TeamSheet({required this.task});

  final TaskDetail task;

  @override
  ConsumerState<_TeamSheet> createState() => _TeamSheetState();
}

class _TeamSheetState extends ConsumerState<_TeamSheet> {
  late var _helpers = widget.task.summary.helpers;
  var _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(tasksRepositoryProvider).setHelpers(widget.task.id, _helpers);
      if (!mounted) return;
      showToast(context, 'Equipo guardado. Ya les avisamos.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(taskAssignablesProvider);
    final s = widget.task.summary;
    return SheetScaffold(
      title: 'Equipo de la tarea',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Encargado general: ${s.assigneeName ?? 'sin asignar'}', style: CustomTypography.bodySmall),
            const SizedBox(height: 14),
            if (people.hasError)
              ErrorState(message: errorMessage(people.error!), onRetry: () => ref.invalidate(taskAssignablesProvider))
            else if (!people.hasValue)
              const Skeleton(width: double.infinity, height: 56)
            else
              TeamEditor(
                leadId: s.assigneeId,
                helpers: _helpers,
                people: people.requireValue,
                sections: [for (final (name, _) in widget.task.bySection) name],
                propertyId: s.property.id,
                onChanged: (h) => setState(() => _helpers = h),
              ),
            const SizedBox(height: 20),
            PrimaryButton(label: 'Guardar equipo', isLoading: _saving, onPressed: _saving ? null : _save),
          ],
        ),
      ),
    );
  }
}
