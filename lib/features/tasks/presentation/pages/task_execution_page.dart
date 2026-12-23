import 'dart:async';

import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/tasks/models/task_detail.dart';
import 'package:argos_app/features/tasks/models/task_summary.dart';
import 'package:argos_app/features/tasks/models/task_work.dart';
import 'package:argos_app/features/tasks/presentation/providers/task_detail_controller.dart';
import 'package:argos_app/features/tasks/presentation/widgets/consumption_sheet.dart';
import 'package:argos_app/features/tasks/presentation/widgets/task_photos.dart';
import 'package:argos_app/features/uploads/presentation/providers/upload_providers.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// B4 · Ejecución: checklist por secciones.
///
/// Cabecera fija con la propiedad, el cronómetro desde el inicio y el
/// avance; secciones plegables con cada punto (casilla de 32 dp, foto
/// requerida, miniaturas con su estado de subida y cámara). Marcar guarda al
/// instante en el teléfono y se envía en cuanto hay red. Mantener presionado
/// el título de una sección la marca completa.
class TaskExecutionPage extends ConsumerWidget {
  const TaskExecutionPage({super.key, required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final load = ref.watch(taskDetailControllerProvider(taskId));
    final task = load.valueOrNull?.task;
    if (task == null) {
      return FormScaffold(
        title: 'Checklist',
        onBack: () => context.pop(),
        children: [
          if (load.hasError)
            ErrorState(
              message: errorMessage(load.error!),
              onRetry: () => ref.invalidate(taskDetailControllerProvider(taskId)),
            )
          else
            const Center(child: CircularProgressIndicator()),
        ],
      );
    }
    if (task.summary.status != TaskStatus.inProgress) {
      // Ya se cerró (o la devolvieron/cancelaron): vuelve al detalle.
      return FormScaffold(
        title: task.summary.property.name,
        onBack: () => context.pop(),
        children: [
          EmptyState(
            icon: CustomIcons.done,
            title: task.summary.status.isFinished ? 'Tarea cerrada' : 'La tarea no está en curso',
            message: 'Vuelve al detalle para ver su estado.',
            actionLabel: 'Ver detalle',
            onAction: () => context.pop(),
          ),
        ],
      );
    }
    return _Execution(task: task);
  }
}

class _Execution extends ConsumerStatefulWidget {
  const _Execution({required this.task});

  final TaskDetail task;

  @override
  ConsumerState<_Execution> createState() => _ExecutionState();
}

class _ExecutionState extends ConsumerState<_Execution> {
  final _collapsed = <String>{};
  Timer? _tick;

  TaskDetail get task => widget.task;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    // Al abrir, solo la primera sección propia con pendientes queda abierta.
    final firstOpen = task.bySection
        .where((s) => task.canTouch(s.$1) && s.$2.any((i) => !i.isDone))
        .firstOrNull
        ?.$1;
    for (final (name, _) in task.bySection) {
      if (firstOpen != null && name != firstOpen) _collapsed.add(name);
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  TaskDetailController get _ctl => ref.read(taskDetailControllerProvider(task.id).notifier);

  /// Mi tiempo en la tarea; si no es de mi equipo, desde que se inició.
  String _elapsed() {
    final mine = task.myWork;
    if (mine != null) return workLabel(mine.total(DateTime.now()));
    if (task.summary.helpers.isNotEmpty && (task.me != null || task.isTeamLead)) return '0 min';
    final started = task.summary.startedAt;
    if (started == null) return '0 min';
    final d = DateTime.now().difference(started);
    return workLabel(d.isNegative ? Duration.zero : d);
  }

  Future<void> _toggle(ChecklistItem item, bool value) async {
    unawaited(HapticFeedback.selectionClick());
    try {
      await _ctl.setItem(item.id, isDone: value);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    }
  }

  Future<void> _photo(ChecklistItem item, List<ItemPhoto> photos) async {
    final taken = await takeItemPhotos(
      context,
      ref,
      item: item,
      photos: photos,
      propertyCode: task.summary.property.code,
    );
    if (taken == 0 || !mounted) return;
    // Con la foto que faltaba, el punto queda marcado solo.
    final kind = nextKind(item, photos);
    final stillMissing = item.requiresBeforeAfter && kind == PhotoKind.before;
    if (!item.isDone && !stillMissing) await _toggle(item, true);
  }

  /// Empieza o termina mi parte: con eso se mide mi tiempo. Al subempleado,
  /// además, le avisa al encargado que su parte está lista.
  Future<void> _myPart(bool done) async {
    final me = task.me;
    final own = me == null ? const <String>{} : task.sectionsFor(me);
    if (done && task.items.any((i) => own.contains(i.section) && !i.isDone)) {
      showToast(context, 'Te faltan puntos por marcar en ${own.join(', ')}.');
      return;
    }
    try {
      await _ctl.setMyPart(done);
      if (!mounted || !done) return;
      showToast(context, me == null ? 'Tu tiempo quedó detenido.' : 'Listo. Le avisamos al encargado.');
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    }
  }

  Future<void> _notes(ChecklistItem item) async {
    final text = await showArgosSheet<String>(
      context,
      builder: (_) => _NoteSheet(item: item),
    );
    if (text == null) return;
    await _ctl.setItem(item.id, notes: text);
  }

  @override
  Widget build(BuildContext context) {
    final s = task.summary;
    final total = task.items.length;
    final done = task.doneCount;
    final me = task.me;
    // Las áreas propias primero.
    final sections = [
      ...task.bySection.where((s) => task.canTouch(s.$1)),
      ...task.bySection.where((s) => !task.canTouch(s.$1)),
    ];
    return ArgosScaffold(
      padded: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Header(
              title: s.property.name,
              overline: '${s.property.code} · ${s.label}',
              elapsed: _elapsed(),
              elapsedLabel: task.myWork == null && !s.helpers.isNotEmpty
                  ? 'En curso'
                  : task.myWork?.running ?? false
                  ? 'Mi tiempo'
                  : 'Mi tiempo · detenido',
              done: done,
              total: total,
              onBack: () => context.pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  if (task.returnedAreas.isNotEmpty) ...[
                    _Notice(
                      icon: CustomIcons.retry,
                      text: task.isMyTurn
                          ? 'Te toca corregir: ${task.returnedAreas.join(', ')}. Este tiempo se suma al tuyo.'
                          : 'Devolvieron ${task.returnedAreas.join(', ')}. Le toca a ${task.returnedNames.join(', ')}; a ti no te suma tiempo.',
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (task.isTeamLead && task.isMyTurn) ...[
                    _Notice(
                      icon: CustomIcons.time,
                      text: task.myWork?.running ?? false
                          ? 'Tu tiempo está corriendo. Si ya terminaste lo tuyo, detenlo mientras esperas al equipo.'
                          : 'Tu tiempo está detenido.',
                      action: task.myWork?.running ?? false ? 'Terminé lo mío' : 'Seguir',
                      onAction: () => _myPart(task.myWork?.running ?? false),
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (final (name, items) in sections) ...[
                    _SectionTitle(
                      name: name,
                      done: items.where((i) => i.isDone).length,
                      total: items.length,
                      owners: task.ownersOf(name),
                      collapsed: _collapsed.contains(name),
                      onTap: () => setState(
                        () => _collapsed.contains(name) ? _collapsed.remove(name) : _collapsed.add(name),
                      ),
                      onLongPress: () async {
                        if (!task.canTouch(name)) return;
                        final allDone = items.every((i) => i.isDone);
                        final blocked = !allDone && items.any((i) => i.needsPhotos && !i.isDone);
                        if (blocked) {
                          showToast(context, 'Hay puntos con foto pendiente en $name.');
                          return;
                        }
                        unawaited(HapticFeedback.mediumImpact());
                        await _ctl.setSection(name, !allDone);
                      },
                    ),
                    if (!_collapsed.contains(name))
                      for (final item in items)
                        _ItemRow(
                          item: item,
                          mine: task.canTouch(name),
                          showWho: s.helpers.isNotEmpty,
                          onToggle: (v) => _toggle(item, v),
                          onPhoto: (photos) => _photo(item, photos),
                          onNotes: () => _notes(item),
                        ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
            _Footer(
              onSupplies: s.type.isCleaning
                  ? () => showConsumptionSheet(context, task)
                  : null,
              onClose: task.canClose || me == null
                  ? () => context.push('/tasks/${task.id}/close')
                  : !task.isMyTurn
                  ? null
                  : () => _myPart(me.doneAt == null && (task.myWork?.running ?? false)),
              closeLabel: !task.canClose && me != null
                  ? (!task.isMyTurn
                        ? 'Tu parte está lista'
                        : me.doneAt != null
                        ? 'Reabrir mi parte'
                        : task.myWork?.running ?? false
                        ? 'Terminé mi parte'
                        : 'Empezar mi parte')
                  : s.title != null
                  ? 'Cerrar tarea'
                  : s.type.isCleaning
                  ? 'Cerrar limpieza'
                  : 'Cerrar ${s.type.label.toLowerCase()}',
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.overline,
    required this.elapsed,
    required this.elapsedLabel,
    required this.done,
    required this.total,
    required this.onBack,
  });

  final String title;
  final String overline;
  final String elapsed;
  final String elapsedLabel;
  final int done;
  final int total;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: CustomColors.primary,
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Volver',
                icon: const Icon(CustomIcons.arrowBack, color: Colors.white),
                onPressed: onBack,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      overline.toUpperCase(),
                      style: CustomTypography.label.copyWith(color: Colors.white70),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CustomTypography.sectionTitle.copyWith(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              children: [
                SummaryChip(value: elapsed, label: elapsedLabel),
                const SizedBox(width: 10),
                SummaryChip(
                  value: '$done/$total',
                  label: 'Puntos',
                  valueColor: done == total ? CustomColors.secondary : Colors.white,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: ProgressBar(
              value: total == 0 ? 0 : done / total,
              trackColor: Colors.white24,
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso sobre el checklist, con una acción opcional.
class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.action, this.onAction});

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
    decoration: BoxDecoration(color: CustomColors.warningSoft, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        Icon(icon, size: 20, color: CustomColors.warning),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: CustomTypography.bodySmall.copyWith(color: CustomColors.textBody))),
        if (action != null) ...[
          const SizedBox(width: 10),
          TertiaryButton(label: action!, isExpanded: false, onPressed: onAction),
        ],
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.name,
    required this.done,
    required this.total,
    required this.collapsed,
    this.owners = const [],
    required this.onTap,
    required this.onLongPress,
  });

  final String name;
  final int done;
  final int total;
  final bool collapsed;

  /// Subempleados a cargo del área.
  final List<String> owners;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final complete = done == total;
    return Semantics(
      button: true,
      hint: 'Mantén presionado para marcar toda la sección',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(name, style: CustomTypography.cardTitle)),
                  Text(
                    '$done/$total',
                    style: CustomTypography.data.copyWith(
                      color: complete ? CustomColors.success : CustomColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: collapsed ? -0.25 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(CustomIcons.expand, color: CustomColors.textSecondary),
                  ),
                ],
              ),
              if (owners.isNotEmpty) Text(owners.join(', '), style: CustomTypography.bodySmall),
              const SizedBox(height: 8),
              ProgressBar(
                value: total == 0 ? 0 : done / total,
                height: 4,
                fillColor: complete ? CustomColors.success : CustomColors.secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemRow extends ConsumerWidget {
  const _ItemRow({
    required this.item,
    this.mine = true,
    this.showWho = false,
    required this.onToggle,
    required this.onPhoto,
    required this.onNotes,
  });

  final ChecklistItem item;

  /// El punto es del área de quien consulta (si no, solo lo ve).
  final bool mine;

  /// Muestra quién lo marcó (tareas en equipo).
  final bool showWho;
  final ValueChanged<bool> onToggle;
  final ValueChanged<List<ItemPhoto>> onPhoto;
  final VoidCallback onNotes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uploads = ref.watch(entityUploadsProvider(checklistEntity, item.id)).valueOrNull ?? const [];
    final photos = mergePhotos(item, uploads);
    final missing = missingPhotos(item, photos);
    final description = [
      if (item.requiresBeforeAfter)
        missing == 0
            ? 'Antes y después listos'
            : 'Falta foto ${nextKind(item, photos).label.toLowerCase()}',
      if (showWho && item.isDone && item.doneByName != null) 'Lo marcó ${item.doneByName}',
      if (item.notes != null && item.notes!.isNotEmpty) 'Nota: ${item.notes}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onLongPress: mine ? onNotes : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: missing > 0 && !item.isDone ? CustomColors.warningSoft : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: ChecklistItemRow(
            label: item.text,
            checked: item.isDone,
            description: description.isEmpty ? null : description,
            requiresPhoto: item.needsPhotos,
            photos: [
              for (final p in photos)
                PhotoItem(
                  image: photoImage(ref, p),
                  status: photoStatus(p),
                  progress: p.local?.progress,
                  onRetry: p.failed ? () => ref.read(uploadQueueProvider).retry(p.local!.id) : null,
                ),
            ],
            onChanged: !mine || (missing > 0 && !item.isDone) ? null : onToggle,
            onTakePhoto: mine ? () => onPhoto(photos) : null,
            onOpenPhoto: (i) => showPhotoViewer(context, ref, photos[i]),
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.onClose, required this.closeLabel, this.onSupplies});

  final VoidCallback? onClose;
  final String closeLabel;
  final VoidCallback? onSupplies;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: CustomColors.surface,
        border: Border(top: BorderSide(color: CustomColors.border)),
      ),
      child: Row(
        children: [
          if (onSupplies != null) ...[
            Expanded(flex: 2, child: SecondaryButton(label: 'Insumos', onPressed: onSupplies)),
            const SizedBox(width: 12),
          ],
          Expanded(flex: 3, child: PrimaryButton(label: closeLabel, onPressed: onClose)),
        ],
      ),
    );
  }
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.item});

  final ChecklistItem item;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _text = TextEditingController(text: widget.item.notes ?? '');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
    title: 'Nota del punto',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.item.text, style: CustomTypography.bodySmall),
        const SizedBox(height: 12),
        AppTextField(controller: _text, hintText: 'Ej.: falta un foco en la lámpara', maxLines: 3),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Guardar nota',
          onPressed: () => Navigator.of(context).pop(_text.text.trim()),
        ),
      ],
    ),
  );
}
