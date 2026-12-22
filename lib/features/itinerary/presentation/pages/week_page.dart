import 'package:argos_app/core/utils/date_labels.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:argos_app/features/tasks/models/task_summary.dart';
import 'package:argos_app/features/tasks/presentation/providers/agenda_providers.dart';
import 'package:argos_app/features/tasks/presentation/widgets/agenda_task_card.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const _shortWeekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
const _shortMonths = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// Minutos desde medianoche de "HH:mm".
int? _minutes(String? hhmm) {
  if (hhmm == null) return null;
  final p = hhmm.split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  return h == null || m == null ? null : h * 60 + m;
}

/// Duración programada de una tarea en minutos (90 si no tiene ventana).
int _duration(TaskSummary t) {
  final a = _minutes(t.windowStart);
  final b = _minutes(t.windowEnd);
  if (a == null || b == null || b <= a) return 90;
  return b - a;
}

String _hours(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
}

/// B2 · Mi semana: vista de planificación. Resumen de la semana, carga por
/// día con los colores de cada tipo y la agenda de lunes a domingo en una
/// sola lista. Las flechas pasan a la semana anterior o siguiente.
class WeekPage extends ConsumerStatefulWidget {
  const WeekPage({super.key, this.today});

  /// Fecha de referencia (por defecto, hoy). Útil en pruebas.
  final DateTime? today;

  @override
  ConsumerState<WeekPage> createState() => _WeekPageState();
}

class _WeekPageState extends ConsumerState<WeekPage> {
  late final DateTime _today = _dateOnly(widget.today ?? DateTime.now());
  late DateTime _monday = _mondayOf(_today);
  final _dayKeys = List.generate(7, (_) => GlobalKey());

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime _mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

  List<DateTime> get _days => [for (var i = 0; i < 7; i++) DateTime(_monday.year, _monday.month, _monday.day + i)];
  bool get _isCurrent => _monday == _mondayOf(_today);

  void _move(int weeks) => setState(() => _monday = DateTime(_monday.year, _monday.month, _monday.day + 7 * weeks));

  Future<void> _refresh() async {
    for (final d in _days) {
      ref.invalidate(dayAgendaProvider(d));
    }
    await Future.wait([for (final d in _days) ref.read(dayAgendaProvider(d).future).then((_) {}, onError: (_) {})]);
  }

  String get _rangeLabel {
    final end = _days.last;
    final from = _monday.month == end.month ? '${_monday.day}' : '${_monday.day} ${_shortMonths[_monday.month - 1]}';
    return '$from – ${end.day} ${_shortMonths[end.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final days = _days;
    final agendas = [for (final d in days) ref.watch(dayAgendaProvider(d))];
    final loading = agendas.any((a) => a.isLoading && !a.hasValue);
    final perDay = [
      for (final a in agendas)
        [...?a.valueOrNull?.tasks.where((t) => t.status != TaskStatus.cancelled)]
          ..sort((x, y) => (_minutes(x.windowStart) ?? 0).compareTo(_minutes(y.windowStart) ?? 0)),
    ];
    final all = perDay.expand((d) => d).toList();

    final children = <Widget>[
      _WeekNav(
        label: _rangeLabel,
        caption: _isCurrent
            ? 'Esta semana'
            : (_monday.isBefore(_mondayOf(_today)) ? 'Semana pasada' : 'Próxima semana'),
        onPrev: () => _move(-1),
        onNext: () => _move(1),
        onToday: _isCurrent ? null : () => setState(() => _monday = _mondayOf(_today)),
      ),
      const SizedBox(height: 12),
    ];

    if (loading && all.isEmpty) {
      children.addAll([
        const Skeleton(width: double.infinity, height: 170, radius: CustomDimensions.radiusCard),
        const SizedBox(height: 12),
        const Skeleton(width: double.infinity, height: 120, radius: CustomDimensions.radiusCard),
      ]);
    } else if (agendas.every((a) => a.hasError && !a.hasValue)) {
      children.add(ErrorState(message: 'No pudimos cargar tu semana.', onRetry: _refresh));
    } else {
      children
        ..add(_Summary(tasks: all, past: days.last.isBefore(_today)))
        ..add(const SizedBox(height: 12))
        ..add(
          _LoadChart(
            days: days,
            perDay: perDay,
            today: _today,
            onTapDay: (i) {
              final ctx = _dayKeys[i].currentContext;
              if (ctx != null) {
                Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.05);
              }
            },
          ),
        )
        ..add(const SizedBox(height: 22));
      for (var i = 0; i < 7; i++) {
        children.add(
          _DaySection(
            key: _dayKeys[i],
            date: days[i],
            tasks: perDay[i],
            isToday: days[i] == _today,
            failed: agendas[i].hasError && !agendas[i].hasValue,
            unsynced: agendas[i].valueOrNull?.unsynced ?? const {},
          ),
        );
      }
    }

    return HrPage(
      title: 'Mi semana',
      overline: 'Planificación',
      showBack: false,
      onRefresh: _refresh,
      body: GestureDetector(
        // Deslizar a los lados cambia de semana.
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v.abs() < 300) return;
          _move(v < 0 ? 1 : -1);
        },
        // Sin ListView: este construye solo lo visible y los días de abajo no
        // existen todavía cuando se toca su barra en la gráfica.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );
  }
}

class _WeekNav extends StatelessWidget {
  const _WeekNav({
    required this.label,
    required this.caption,
    required this.onPrev,
    required this.onNext,
    this.onToday,
  });

  final String label;
  final String caption;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppIconButton(icon: Icons.chevron_left_rounded, semanticLabel: 'Semana anterior', onPressed: onPrev),
      Expanded(
        child: GestureDetector(
          onTap: onToday,
          child: Column(
            children: [
              Text(label, textAlign: TextAlign.center, style: CustomTypography.cardTitle.copyWith(fontSize: 17)),
              Text(
                onToday == null ? caption : '$caption · volver a hoy',
                textAlign: TextAlign.center,
                style: CustomTypography.bodySmall.copyWith(color: onToday == null ? null : CustomColors.primary),
              ),
            ],
          ),
        ),
      ),
      AppIconButton(icon: Icons.chevron_right_rounded, semanticLabel: 'Semana siguiente', onPressed: onNext),
    ],
  );
}

class _Summary extends StatelessWidget {
  const _Summary({required this.tasks, required this.past});

  final List<TaskSummary> tasks;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final minutes = tasks.fold<int>(0, (a, t) => a + _duration(t));
    final finished = tasks.where((t) => t.status.isFinished).length;
    final validated = tasks.where((t) => t.status == TaskStatus.validated).length;
    final returned = tasks.where((t) => t.status == TaskStatus.returned).length;
    final byType = <TaskType, int>{};
    for (final t in tasks) {
      byType[t.type] = (byType[t.type] ?? 0) + 1;
    }
    final top = byType.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MetricGrid(
          tiles: [
            MetricTile(icon: CustomIcons.week, label: 'Tareas', value: '${tasks.length}'),
            MetricTile(icon: CustomIcons.time, label: 'Horas programadas', value: _hours(minutes)),
            MetricTile(icon: CustomIcons.check, label: 'Terminadas', value: '$finished', suffix: ' de ${tasks.length}'),
            MetricTile(
              icon: Icons.verified_outlined,
              label: returned > 0 ? 'Validadas · $returned devueltas' : 'Validadas',
              value: '$validated',
            ),
          ],
        ),
        if (top.isNotEmpty) ...[
          const SizedBox(height: 10),
          AppCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                taskTypeTile(top.first.key, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(past ? 'Lo que más hiciste' : 'Lo que más viene', style: CustomTypography.bodySmall),
                      Text(
                        '${top.first.key.label} · ${top.first.value} de ${tasks.length}',
                        style: CustomTypography.body.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Barras de carga por día, apiladas con el color de cada tipo de tarea.
class _LoadChart extends StatelessWidget {
  const _LoadChart({required this.days, required this.perDay, required this.today, required this.onTapDay});

  final List<DateTime> days;
  final List<List<TaskSummary>> perDay;
  final DateTime today;
  final ValueChanged<int> onTapDay;

  @override
  Widget build(BuildContext context) {
    final loads = [for (final d in perDay) d.fold<int>(0, (a, t) => a + _duration(t))];
    final max = loads.fold<int>(0, (a, b) => a > b ? a : b);
    const barHeight = 96.0;
    final types = {for (final d in perDay) ...d.map((t) => t.type)}.toList()
      ..sort((a, b) => a.index.compareTo(b.index));

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CARGA POR DÍA',
            style: CustomTypography.label.copyWith(color: CustomColors.textMuted, letterSpacing: 1.2),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '${_shortWeekdays[i]} ${days[i].day}: ${perDay[i].length} tareas, ${_hours(loads[i])}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onTapDay(i),
                      child: Column(
                        children: [
                          Text(
                            loads[i] == 0 ? '' : _hours(loads[i]).replaceAll(' ', ''),
                            style: CustomTypography.bodySmall.copyWith(fontSize: 10.5),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: barHeight,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: 22,
                                height: max == 0 ? 4 : (barHeight * loads[i] / max).clamp(4, barHeight),
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  color: CustomColors.border,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Column(
                                  children: [
                                    for (final t in perDay[i].reversed)
                                      Expanded(
                                        flex: _duration(t),
                                        child: Container(
                                          margin: const EdgeInsets.only(bottom: 1),
                                          color: taskTypeTint(
                                            t.type,
                                          ).ink.withValues(alpha: t.status.isFinished ? 0.45 : 1),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: days[i] == today
                                ? BoxDecoration(color: CustomColors.primary, borderRadius: BorderRadius.circular(8))
                                : null,
                            child: Text(
                              '${DateLabels.weekdayInitial(days[i])}\n${days[i].day}',
                              textAlign: TextAlign.center,
                              style: CustomTypography.bodySmall.copyWith(
                                fontSize: 11.5,
                                height: 1.25,
                                color: days[i] == today ? CustomColors.onPrimary : null,
                                fontWeight: days[i] == today ? FontWeight.w700 : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (types.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (final t in types)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: taskTypeTint(t).ink, borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(width: 5),
                      Text(t.label, style: CustomTypography.bodySmall.copyWith(fontSize: 11.5)),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    super.key,
    required this.date,
    required this.tasks,
    required this.isToday,
    required this.failed,
    required this.unsynced,
  });

  final DateTime date;
  final List<TaskSummary> tasks;
  final bool isToday;
  final bool failed;
  final Set<String> unsynced;

  @override
  Widget build(BuildContext context) {
    final first = tasks.map((t) => t.windowStart).nonNulls.firstOrNull;
    final last = tasks.map((t) => t.windowEnd ?? t.windowStart).nonNulls.lastOrNull;
    final detail = failed
        ? 'No se pudo cargar'
        : tasks.isEmpty
        ? 'Libre'
        : '${tasks.length} ${tasks.length == 1 ? 'tarea' : 'tareas'}${first == null ? '' : ' · $first–${last ?? first}'}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '${_shortWeekdays[date.weekday - 1]} ${date.day}',
                style: CustomTypography.cardTitle.copyWith(fontSize: 16, color: isToday ? CustomColors.primary : null),
              ),
              if (isToday) ...[const SizedBox(width: 8), const TintLabel(label: 'Hoy', tint: CustomTints.teal)],
              const SizedBox(width: 10),
              Expanded(
                child: Text(detail, style: CustomTypography.bodySmall, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (tasks.isNotEmpty)
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, t) in tasks.indexed) ...[
                    if (i > 0) const Divider(height: 1, color: CustomColors.border),
                    _CompactTask(task: t, unsynced: unsynced.contains(t.id)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CompactTask extends StatelessWidget {
  const _CompactTask({required this.task, required this.unsynced});

  final TaskSummary task;
  final bool unsynced;

  @override
  Widget build(BuildContext context) {
    final (label, variant) = taskStatusBadge(task);
    final finished = task.status.isFinished;
    return InkWell(
      onTap: () => context.push('/tasks/${task.id}', extra: task),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Text(
                task.windowStart ?? '—',
                style: CustomTypography.mono.copyWith(fontSize: 13, color: CustomColors.textSecondary),
              ),
            ),
            Opacity(opacity: finished ? 0.6 : 1, child: taskTypeTile(task.type, size: 30)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.property.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CustomTypography.body.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: finished ? CustomColors.textSecondary : null,
                    ),
                  ),
                  Text(
                    '${task.type.label}${unsynced ? ' · sin sincronizar' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CustomTypography.bodySmall.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            StatusBadge(label: label, variant: variant),
          ],
        ),
      ),
    );
  }
}
