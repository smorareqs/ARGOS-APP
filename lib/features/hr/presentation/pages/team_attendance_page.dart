import 'package:argos_app/core/utils/date_labels.dart';
import 'package:argos_app/features/hr/data/hr_repository.dart';
import 'package:argos_app/features/hr/models/hr.dart';
import 'package:argos_app/features/hr/presentation/widgets/breaks.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:argos_app/features/hr/presentation/widgets/late_justification.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Asistencia del equipo en un día: entrada, desayuno, almuerzo y salida de
/// cada persona, para el administrador y la supervisora.
class TeamAttendancePage extends ConsumerStatefulWidget {
  const TeamAttendancePage({super.key});

  @override
  ConsumerState<TeamAttendancePage> createState() => _TeamAttendancePageState();
}

class _TeamAttendancePageState extends ConsumerState<TeamAttendancePage> {
  late DateTime _date = DateUtils.dateOnly(DateTime.now());

  String get _key => '${monthKey(_date)}-${_date.day.toString().padLeft(2, '0')}';

  Future<void> _refresh() => ref.refresh(teamAttendanceProvider(_key).future).then((_) {}, onError: (_) {});

  void _move(int days) => setState(() => _date = DateTime(_date.year, _date.month, _date.day + days));

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(teamAttendanceProvider(_key));
    final data = async.valueOrNull;
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(_date, now);

    final List<Widget> content;
    if (data == null) {
      content = [
        if (async.isLoading)
          for (var i = 0; i < 3; i++) ...[
            const Skeleton(width: double.infinity, height: 110, radius: CustomDimensions.radiusCard),
            const SizedBox(height: 12),
          ]
        else
          ErrorState(message: 'No pudimos cargar los marcajes de este día.', onRetry: _refresh),
      ];
    } else if (data.isEmpty) {
      content = const [EmptyState(icon: CustomIcons.time, title: 'Sin marcajes', message: 'Nadie marcó entrada este día.')];
    } else {
      final people = <String, List<AttendanceRecord>>{};
      for (final r in data) {
        people.putIfAbsent(r.employeeId, () => []).add(r);
      }
      final breaks = data.expand((r) => r.breaks);
      final eating = breaks.where((b) => b.running).length;
      final over = breaks.where((b) => b.overAt(now) > 0).length;
      content = [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatusBadge(label: people.length == 1 ? '1 persona' : '${people.length} personas', variant: StatusBadgeVariant.operative),
            if (eating > 0) StatusBadge(label: '$eating comiendo', variant: StatusBadgeVariant.inProgress),
            if (over > 0) StatusBadge(label: over == 1 ? '1 comida de más' : '$over comidas de más', variant: StatusBadgeVariant.incident),
          ],
        ),
        const SizedBox(height: 14),
        for (final records in people.values) ...[_PersonCard(records: records, now: now), const SizedBox(height: 12)],
      ];
    }

    return HrPage(
      title: 'Asistencia',
      overline: 'Equipo',
      onRefresh: _refresh,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Row(
            children: [
              AppIconButton(icon: Icons.chevron_left_rounded, semanticLabel: 'Día anterior', onPressed: () => _move(-1)),
              Expanded(
                child: Text(
                  isToday ? 'Hoy' : DateLabels.longDate(_date),
                  textAlign: TextAlign.center,
                  style: CustomTypography.cardTitle.copyWith(fontSize: 17),
                ),
              ),
              AppIconButton(icon: Icons.chevron_right_rounded, semanticLabel: 'Día siguiente', onPressed: isToday ? null : () => _move(1)),
            ],
          ),
          const SizedBox(height: 14),
          ...content,
        ],
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({required this.records, required this.now});

  final List<AttendanceRecord> records;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final late = records.where((r) => r.late).firstOrNull;
    final worked = records.fold<int>(0, (a, r) => a + r.minutesAt(now));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(name: records.first.employeeName, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(records.first.employeeName, style: CustomTypography.cardTitle.copyWith(fontSize: 16)),
                    for (final r in records)
                      Text(
                        r.open ? 'Entró ${hm(r.clockIn)}' : '${hm(r.clockIn)} – ${hm(r.clockOut!)}${r.autoclosed ? ' · sin salida' : ''}',
                        style: CustomTypography.bodySmall,
                      ),
                  ],
                ),
              ),
              Text(durationLabel(worked), style: CustomTypography.label.copyWith(color: CustomColors.textSecondary)),
            ],
          ),
          if (late != null) ...[
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: StatusBadge(label: lateLabel(late), variant: StatusBadgeVariant.incident)),
          ],
          const SizedBox(height: 10),
          if (records.every((r) => r.breaks.isEmpty))
            Text('Sin desayuno ni almuerzo marcados', style: CustomTypography.bodySmall.copyWith(color: CustomColors.textMuted))
          else
            BreaksSummary(breaks: [for (final r in records) ...r.breaks], now: now),
        ],
      ),
    );
  }
}
