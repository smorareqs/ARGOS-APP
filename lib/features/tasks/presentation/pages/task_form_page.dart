import 'package:argos_app/core/utils/date_labels.dart';
import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/tasks/data/datasources/tasks_remote_datasource.dart';
import 'package:argos_app/features/tasks/data/repositories/tasks_repository.dart';
import 'package:argos_app/features/tasks/models/task_detail.dart';
import 'package:argos_app/features/tasks/models/task_summary.dart';
import 'package:argos_app/features/tasks/models/task_team.dart';
import 'package:argos_app/features/tasks/presentation/providers/task_setup_providers.dart';
import 'package:argos_app/features/tasks/presentation/widgets/agenda_task_card.dart';
import 'package:argos_app/features/tasks/presentation/widgets/checklist_editor.dart';
import 'package:argos_app/features/tasks/presentation/widgets/team_editor.dart';
import 'package:argos_app/features/tickets/data/tickets_repository.dart';
import 'package:argos_app/features/tickets/models/ticket.dart';
import 'package:argos_app/features/tickets/presentation/widgets/picker_field.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Nueva tarea (tasks.manage) o plantilla de tarea (tasks.templates).
///
/// Una plantilla llena el tipo, el horario, el equipo y el checklist: solo
/// falta la propiedad y el día. Con [asTemplate] se crea o edita la plantilla
/// misma, así que no pide propiedad ni día.
class TaskFormPage extends ConsumerStatefulWidget {
  const TaskFormPage({super.key, this.asTemplate = false, this.template, this.date});

  final bool asTemplate;

  /// Plantilla por editar ([asTemplate]) o con la que se empieza la tarea.
  final TaskTemplate? template;
  final DateTime? date;

  @override
  ConsumerState<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends ConsumerState<TaskFormPage> {
  final _name = TextEditingController();
  final _notes = TextEditingController();
  var _type = TaskType.checkoutCleaning;
  var _start = '09:00';
  var _end = '11:00';
  var _high = false;
  late DateTime _date = DateUtils.dateOnly(widget.date ?? DateTime.now());
  PropertyOption? _property;
  String? _lead;
  var _helpers = <TaskHelper>[];
  var _items = <DraftItem>[];

  /// El checklist ya es de quien llena (plantilla o editado): cambiar de
  /// propiedad no lo reemplaza.
  var _ownItems = false;
  var _loadingItems = false;
  TaskTemplate? _template;
  var _alsoTemplate = false;
  var _saving = false;

  bool get _hasChecklist => _type != TaskType.maintenance;

  @override
  void initState() {
    super.initState();
    if (widget.template != null) _apply(widget.template!);
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _apply(TaskTemplate t) {
    _template = t;
    _name.text = t.name;
    _notes.text = t.notes ?? '';
    _type = t.type;
    _start = t.start;
    _end = t.end;
    _high = t.highPriority;
    _lead = t.assigneeId;
    _helpers = [...t.helpers];
    _items = [...t.items];
    _ownItems = t.items.isNotEmpty;
    _alsoTemplate = false;
  }

  /// Quienes ya no atienden tareas, o no tienen la propiedad, salen del equipo.
  (String?, List<TaskHelper>) _team(List<TaskAssignee> people) {
    final byId = {
      for (final p in people)
        if (_property == null || p.covers(_property!.id)) p.id: p,
    };
    final lead = byId.containsKey(_lead) ? _lead : null;
    return (
      lead,
      lead == null
          ? const []
          : [
              for (final h in _helpers)
                if (h.userId != lead && byId[h.userId] != null)
                  TaskHelper(userId: h.userId, name: byId[h.userId]!.name, areas: h.areas),
            ],
    );
  }

  Future<void> _pickProperty() async {
    final List<PropertyOption> list;
    try {
      list = await ref.read(reportablePropertiesProvider.future);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
      return;
    }
    if (!mounted) return;
    final picked = await showOptionSheet<PropertyOption>(
      context,
      title: 'Propiedad',
      options: list,
      label: (p) => p.code,
      subtitle: (p) => p.name,
      searchable: list.length > 8,
    );
    if (picked?.value == null) return;
    setState(() => _property = picked!.value);
    await _loadChecklist();
  }

  /// Trae el checklist de la propiedad para ajustarlo aquí mismo.
  Future<void> _loadChecklist() async {
    final property = _property;
    if (property == null || _ownItems || !_hasChecklist) return;
    setState(() => _loadingItems = true);
    try {
      final items = await ref.read(tasksRepositoryProvider).defaultChecklist(property.id);
      if (mounted && !_ownItems && _property?.id == property.id) setState(() => _items = items);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _loadingItems = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(now) ? now : _date,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime(bool start) async {
    final current = start ? _start : _end;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(current.substring(0, 2)),
        minute: int.parse(current.substring(3, 5)),
      ),
    );
    if (picked == null) return;
    final v = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() => start ? _start = v : _end = v);
  }

  Future<void> _save(List<TaskAssignee> people) async {
    if (_start.compareTo(_end) >= 0) {
      showToast(context, 'La hora de fin debe ser después del inicio.');
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(tasksRepositoryProvider);
    final (lead, helpers) = _team(people);
    final name = _name.text.trim();
    final notes = _notes.text.trim();
    final shared = <String, Object?>{
      'type': _type.wire,
      'priority': _high ? 'high' : 'normal',
      'start': _start,
      'end': _end,
      'notes': notes.isEmpty ? null : notes,
      'assignee_id': lead,
      'helpers': [for (final h in helpers) h.toJson()],
    };
    final items = [for (final i in _items) i.toJson()];
    try {
      if (widget.asTemplate) {
        await repo.saveTemplate(widget.template?.id, {...shared, 'name': name, 'items': items});
      } else {
        // Primero la plantilla: si el nombre ya existe, no queda una tarea a medias.
        if (_alsoTemplate) {
          await repo.saveTemplate(null, {...shared, 'name': name, 'items': items});
          ref.invalidate(taskTemplatesProvider);
          if (mounted) setState(() => _alsoTemplate = false);
        }
        await repo.create({
          ...shared,
          'property_id': _property!.id,
          'date': TasksRemoteDataSource.isoDate(_date),
          'title': name.isEmpty ? null : name,
          'template_id': ?_template?.id,
          // Sin cambios, el servidor copia el de la propiedad.
          if (_ownItems) 'items': items,
        });
      }
      ref.invalidate(taskTemplatesProvider);
      if (!mounted) return;
      showToast(
        context,
        widget.asTemplate
            ? 'Plantilla guardada.'
            : 'Tarea creada para el ${DateLabels.longDate(_date).toLowerCase()}.',
      );
      context.pop(_date);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(taskAssignablesProvider);
    final templates = widget.asTemplate ? null : ref.watch(taskTemplatesProvider).valueOrNull;
    final session = ref.watch(sessionControllerProvider);
    final canTemplate = session is AuthSignedIn && session.session.can('tasks.templates');
    final (lead, helpers) = _team(people.valueOrNull ?? const []);
    final named = _name.text.trim().isNotEmpty;
    final ready =
        people.hasValue &&
        !_loadingItems &&
        (widget.asTemplate ? named : _property != null && (!_alsoTemplate || named));

    return FormScaffold(
      title: widget.asTemplate
          ? (widget.template == null ? 'Nueva plantilla' : 'Editar plantilla')
          : 'Nueva tarea',
      subtitle: widget.asTemplate ? 'Déjala armada una vez y solo elige la propiedad y el día.' : null,
      onBack: () => context.pop(),
      footer: PrimaryButton(
        label: widget.asTemplate ? 'Guardar plantilla' : 'Crear tarea',
        isLoading: _saving,
        onPressed: ready && !_saving ? () => _save(people.requireValue) : null,
      ),
      children: [
        if (templates != null && templates.isNotEmpty) ...[
          Text('EMPEZAR CON UNA PLANTILLA', style: CustomTypography.label),
          const SizedBox(height: 4),
          FilterChips<String>(
            padding: EdgeInsets.zero,
            options: [for (final t in templates) FilterOption(value: t.id, label: t.name)],
            selected: {if (_template != null) _template!.id},
            onChanged: (ids) {
              setState(() {
                if (ids.isEmpty) {
                  _template = null;
                } else {
                  _apply(templates.firstWhere((t) => t.id == ids.first));
                }
              });
              _loadChecklist();
            },
          ),
          const SizedBox(height: 20),
        ],
        if (!widget.asTemplate) ...[
          LabeledField(
            label: 'Propiedad',
            field: PickerField(
              icon: CustomIcons.property,
              value: _property == null ? null : '${_property!.code} · ${_property!.name}',
              placeholder: 'Elige la propiedad',
              onTap: _pickProperty,
            ),
          ),
          const SizedBox(height: 20),
        ],
        LabeledField(
          label: widget.asTemplate || _alsoTemplate ? 'Nombre' : 'Nombre (opcional)',
          field: AppTextField(
            controller: _name,
            hintText: 'Ej.: Preparar cuna',
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 20),
        Text('TIPO', style: CustomTypography.label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final t in TaskType.values)
              ChoiceChip(
                avatar: Icon(taskTypeIcon(t), size: 18),
                label: Text(t.label),
                showCheckmark: false,
                selected: _type == t,
                onSelected: (_) {
                  setState(() {
                    _type = t;
                    if (!_ownItems) _items = [];
                  });
                  _loadChecklist();
                },
              ),
          ],
        ),
        const SizedBox(height: 20),
        Text('CUÁNDO', style: CustomTypography.label),
        const SizedBox(height: 8),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              if (!widget.asTemplate)
                AppListTile(icon: CustomIcons.today, title: DateLabels.longDate(_date), onTap: _pickDate),
              AppListTile(icon: CustomIcons.time, title: 'Empieza a las $_start', onTap: () => _pickTime(true)),
              AppListTile(icon: CustomIcons.time, title: 'Termina a las $_end', onTap: () => _pickTime(false)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('ENCARGADO GENERAL', style: CustomTypography.label),
        const SizedBox(height: 4),
        Text('Inicia la tarea, la cierra y responde por ella.', style: CustomTypography.bodySmall),
        const SizedBox(height: 8),
        if (people.hasError)
          ErrorState(message: errorMessage(people.error!), onRetry: () => ref.invalidate(taskAssignablesProvider))
        else if (!people.hasValue)
          const Skeleton(width: double.infinity, height: 56)
        else ...[
          PickerField(
            icon: CustomIcons.person,
            value: people.requireValue.where((p) => p.id == lead).firstOrNull?.name,
            placeholder: 'Sin asignar',
            onTap: () async {
              final options = [
                for (final p in people.requireValue)
                  if (_property == null || p.covers(_property!.id)) p,
              ];
              final picked = await showOptionSheet<TaskAssignee>(
                context,
                title: 'Encargado general',
                options: options,
                label: (p) => p.name,
                subtitle: (p) => p.role,
                searchable: options.length > 8,
                noneLabel: 'Sin asignar',
              );
              if (picked != null) setState(() => _lead = picked.value?.id);
            },
          ),
          const SizedBox(height: 20),
          Text('SUBEMPLEADOS', style: CustomTypography.label),
          const SizedBox(height: 4),
          Text('Cada quien con el área que le toca.', style: CustomTypography.bodySmall),
          const SizedBox(height: 8),
          TeamEditor(
            leadId: lead,
            helpers: helpers,
            people: people.requireValue,
            sections: sectionsOf(_items),
            propertyId: _property?.id,
            onChanged: (h) => setState(() => _helpers = h),
          ),
          if (_property != null && (lead != _lead || helpers.length < _helpers.length)) ...[
            const SizedBox(height: 8),
            Text(
              'Parte del equipo de la plantilla no tiene asignada esta propiedad y quedó fuera.',
              style: CustomTypography.bodySmall.copyWith(color: CustomColors.warning),
            ),
          ],
        ],
        const SizedBox(height: 24),
        Text('CHECKLIST Y FOTOS', style: CustomTypography.label),
        const SizedBox(height: 4),
        Text(
          _items.isEmpty && !_ownItems && _property == null && !widget.asTemplate && _hasChecklist
              ? 'Al elegir la propiedad aparece su checklist para ajustarlo.'
              : 'Toca un punto para decidir si pide foto de antes y después, una foto o ninguna.',
          style: CustomTypography.bodySmall,
        ),
        const SizedBox(height: 10),
        if (_loadingItems)
          const Skeleton(width: double.infinity, height: 140, radius: CustomDimensions.radiusCard)
        else
          ChecklistEditor(
            items: _items,
            onChanged: (items) => setState(() {
              _items = items;
              _ownItems = true;
            }),
          ),
        const SizedBox(height: 24),
        LabeledField(
          label: 'Notas',
          field: AppTextField(controller: _notes, hintText: 'Indicaciones para el equipo', maxLines: 4),
        ),
        const SizedBox(height: 16),
        _SwitchRow(
          title: 'Prioridad alta',
          value: _high,
          onChanged: (v) => setState(() => _high = v),
        ),
        if (!widget.asTemplate && canTemplate && _template == null)
          _SwitchRow(
            title: 'Guardar también como plantilla',
            subtitle: named ? null : 'Ponle un nombre arriba para encontrarla.',
            value: _alsoTemplate,
            onChanged: (v) => setState(() => _alsoTemplate = v),
          ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: CustomTypography.body),
              if (subtitle != null) Text(subtitle!, style: CustomTypography.bodySmall),
            ],
          ),
        ),
        AppToggle(value: value, semanticLabel: title, onChanged: onChanged),
      ],
    ),
  );
}
