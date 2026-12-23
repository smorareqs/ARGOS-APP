import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/hospitality/data/hospitality_repository.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:argos_app/features/tasks/data/task_queue_repository.dart';
import 'package:argos_app/features/tasks/presentation/widgets/agenda_task_card.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// B · Cola de hoy (fase07 §4.5): las limpiezas en el orden en que se van
/// desocupando las propiedades. Quien limpia toma la siguiente; seguridad o la
/// ama de llaves marcan "Ya salió".
class TaskQueuePage extends ConsumerStatefulWidget {
  const TaskQueuePage({super.key});

  @override
  ConsumerState<TaskQueuePage> createState() => _TaskQueuePageState();
}

class _TaskQueuePageState extends ConsumerState<TaskQueuePage> {
  bool _busy = false;

  Set<String> get _perms {
    final s = ref.read(sessionControllerProvider);
    return s is AuthSignedIn ? s.session.permissions : const <String>{};
  }

  Future<void> _refresh() => ref.refresh(taskQueueProvider.future).then((_) {}, onError: (_) {});

  Future<void> _act(Future<void> Function() fn, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await fn();
      if (mounted) showToast(context, done);
      await _refresh();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail);
    } catch (_) {
      if (mounted) showToast(context, 'No se pudo. Revisa tu conexión e intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _takeNext() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final id = await ref.read(taskQueueRepositoryProvider).takeNext();
      if (!mounted) return;
      if (id == null) {
        showToast(context, 'No hay limpiezas listas sin responsable. Te avisamos cuando salga alguien.');
        await _refresh();
        return;
      }
      showToast(context, 'Es tuya. ¡Adelante!');
      ref.invalidate(taskQueueProvider);
      await context.push('/tasks/$id');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail);
    } catch (_) {
      if (mounted) showToast(context, 'No se pudo. Revisa tu conexión e intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _departed(QueueEntry e) async {
    final r = e.reservation!;
    final ok = await showConfirmSheet(
      context,
      title: '¿Ya salió ${r.guestName ?? r.code}?',
      message: '${e.task.property.code} queda libre y su limpieza pasa a "Listas".',
      confirmLabel: 'Sí, ya salió',
    );
    if (!ok) return;
    await _act(() => ref.read(hospitalityRepositoryProvider).checkOut(r.id!), 'Listo: ${e.task.property.code} ya se puede limpiar.');
  }

  Future<void> _ready(QueueEntry e) =>
      _act(() => ref.read(taskQueueRepositoryProvider).markReady(e.task.id), '${e.task.property.code} quedó lista.');

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(taskQueueProvider);
    final q = async.valueOrNull;
    final perms = _perms;
    final canTake = perms.contains('tasks.execute');
    final canDepart = perms.contains('reservations.departure') || perms.contains('reservations.checkin');
    final canReady = perms.contains('tasks.assign') || perms.contains('tasks.manage');

    Widget body;
    if (q == null && async.isLoading) {
      body = hrLoading(cards: 3, first: 120);
    } else if (q == null) {
      body = hrError(async.error, _refresh);
    } else {
      final empty = q.waiting.isEmpty && q.ready.isEmpty && q.inProgress.isEmpty && q.done.isEmpty;
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _Summary(queue: q, canTake: canTake, busy: _busy, onTake: _takeNext),
          if (empty) ...[
            const SizedBox(height: 40),
            const EmptyState(icon: CustomIcons.calendar, title: 'Sin limpiezas hoy', message: 'Cuando haya salidas aparecerán aquí.'),
          ],
          if (q.ready.isNotEmpty) ..._section('Listas para limpiar · ${q.ready.length}', [
            for (final e in q.ready) _EntryCard(entry: e),
          ]),
          if (q.inProgress.isNotEmpty) ..._section('En proceso · ${q.inProgress.length}', [
            for (final e in q.inProgress) _EntryCard(entry: e),
          ]),
          if (q.waiting.isNotEmpty) ..._section('Todavía ocupadas · ${q.waiting.length}', [
            for (final e in q.waiting)
              _EntryCard(
                entry: e,
                action: e.reservation?.id != null && canDepart
                    ? TextButton.icon(
                        onPressed: _busy ? null : () => _departed(e),
                        icon: const Icon(CustomIcons.checkOut, size: 18),
                        label: const Text('Ya salió'),
                      )
                    : e.reservation == null && (canReady || e.task.assigneeId != null)
                    ? TextButton.icon(
                        onPressed: _busy ? null : () => _ready(e),
                        icon: const Icon(CustomIcons.check, size: 18),
                        label: const Text('Marcar lista'),
                      )
                    : null,
              ),
          ]),
          if (q.done.isNotEmpty) ..._section('Terminadas · ${q.done.length}', [
            for (final e in q.done) _EntryCard(entry: e),
          ]),
        ],
      );
    }

    return HrPage(title: 'Cola de hoy', overline: 'Limpiezas', onRefresh: _refresh, body: body);
  }

  List<Widget> _section(String title, List<Widget> cards) => [
    const SizedBox(height: 18),
    SectionHeader(title: title),
    const SizedBox(height: 8),
    for (final c in cards) ...[c, const SizedBox(height: 10)],
  ];
}

class _Summary extends StatelessWidget {
  const _Summary({required this.queue, required this.canTake, required this.busy, required this.onTake});

  final TaskQueue queue;
  final bool canTake;
  final bool busy;
  final VoidCallback onTake;

  @override
  Widget build(BuildContext context) {
    final free = queue.free;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            free == 0 ? 'Nada listo sin responsable' : (free == 1 ? '1 limpieza lista' : '$free limpiezas listas'),
            style: CustomTypography.sectionTitle,
          ),
          const SizedBox(height: 4),
          Text(
            '${queue.waiting.length} todavía ocupadas · ${queue.inProgress.length} en proceso · ${queue.done.length} terminadas',
            style: CustomTypography.bodySmall,
          ),
          if (canTake) ...[
            const SizedBox(height: 12),
            PrimaryButton(label: 'Tomar la siguiente', trailingIcon: CustomIcons.play, isLoading: busy, onPressed: onTake),
          ],
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry, this.action});

  final QueueEntry entry;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final r = entry.reservation;
    final facts = [
      if (r != null && r.checkedOutAt != null) 'Salió ${_hm(r.checkedOutAt!)}',
      if (r != null && r.checkedOutAt == null && r.checkOutTime.isNotEmpty) 'Sale ${r.checkOutTime}',
      if (r == null && entry.readyAt != null) 'Lista desde ${_hm(entry.readyAt!)}',
      if (entry.nextArrivalCode != null) 'Llegan ${entry.nextArrivalTime}',
      if (entry.dueAt != null) 'Lista antes de ${_hm(entry.dueAt!)}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgendaTaskCard(task: entry.task, showAssignee: true, onTap: () => context.push('/tasks/${entry.task.id}')),
        if (facts.isNotEmpty || action != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
            child: Row(
              children: [
                Expanded(child: Text(facts.join(' · '), style: CustomTypography.bodySmall)),
                ?action,
              ],
            ),
          ),
      ],
    );
  }
}
