import 'package:argos_app/features/hospitality/models/hospitality.dart' show parseDay;
import 'package:argos_app/features/hr/data/staff_repository.dart';
import 'package:argos_app/features/hr/models/hr.dart' show dayMonth, weekdayDay;
import 'package:argos_app/features/hr/models/staff.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Colores de la leyenda de turnos y de los días sin turno, como en la web
/// (`plan.model.ts`): fondo y tinta.
const _shiftColors = <String, (Color, Color)>{
  'sun': (Color(0xFFF8E5BD), Color(0xFF7A4F0E)),
  'sky': (Color(0xFFDBE8F0), Color(0xFF2C5874)),
  'night': (Color(0xFF1F3F47), Color(0xFFE9F1EF)),
  'ink': (Color(0xFF1F3F47), Color(0xFFE9F1EF)),
  'teal': (Color(0xFFDFEAE7), Color(0xFF003841)),
  'terracotta': (Color(0xFFF2D9CB), Color(0xFF86391A)),
  'clay': (Color(0xFFF2D9CB), Color(0xFF86391A)),
  'sage': (Color(0xFFD7EAD0), Color(0xFF2F5B33)),
  'sand': (Color(0xFFECE6D8), Color(0xFF5A5A52)),
  'rose': (Color(0xFFF6D5D3), Color(0xFF8A2C33)),
  'plum': (Color(0xFFE2D8F0), Color(0xFF4F3A7A)),
  'aqua': (Color(0xFFC9EEF0), Color(0xFF155E64)),
  'olive': (Color(0xFFE3DBBD), Color(0xFF5B5220)),
  'slate': (Color(0xFFD2D7DB), Color(0xFF2F373E)),
};

const _dayColors = <String, (Color, Color)>{
  'rest': (Color(0xFFF6D5D3), Color(0xFF8A2C33)),
  'leave': (Color(0xFFE2D8F0), Color(0xFF4F3A7A)),
  'holiday': (Color(0xFFCDE0F4), Color(0xFF24507A)),
};

(Color, Color) _colorsOf(RosterDay d) {
  if (d.absence == 'vacation') return _shiftColors['aqua']!;
  if (d.absence == 'leave') return _dayColors['leave']!;
  if (d.works) return _shiftColors[d.shift!.color] ?? _shiftColors['sky']!;
  return _dayColors[d.kind] ?? _dayColors['rest']!;
}

/// B · Mis turnos: las próximas cuatro semanas, con lo que se armó en el
/// cuadro (descanso, permiso, asueto y notas), cambios y ausencias.
class RosterPage extends ConsumerWidget {
  const RosterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myRosterProvider);
    final roster = async.valueOrNull;
    Future<void> refresh() => ref.refresh(myRosterProvider.future).then((_) {}, onError: (_) {});

    Widget body;
    if (roster == null && async.isLoading) {
      body = hrLoading(cards: 3, first: 120);
    } else if (roster == null) {
      body = hrError(async.error, refresh);
    } else if (roster.days.isEmpty) {
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 60),
          EmptyState(icon: CustomIcons.calendar, title: 'Aún no tienes turnos', message: 'Cuando armen tu horario aparecerá aquí.'),
        ],
      );
    } else {
      final today = roster.days.where((d) => d.date == roster.today).firstOrNull ?? roster.days.first;
      final weeks = <List<RosterDay>>[];
      for (final d in roster.days) {
        final day = parseDay(d.date);
        if (weeks.isEmpty || day.weekday == DateTime.monday) weeks.add([]);
        weeks.last.add(d);
      }
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _TodayCard(day: today, isToday: today.date == roster.today),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Pedir vacaciones, permiso o cambio',
            onPressed: () => context.push('/hr/requests/new'),
          ),
          for (final week in weeks) ...[
            const SizedBox(height: 18),
            SectionHeader(title: 'Semana del ${dayMonth(parseDay(week.first.date))}'),
            const SizedBox(height: 8),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < week.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: CustomColors.border),
                    _DayRow(day: week[i], isToday: week[i].date == roster.today),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    }

    return HrPage(title: 'Mis turnos', overline: 'Horario', onRefresh: refresh, body: body);
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.day, required this.isToday});

  final RosterDay day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _colorsOf(day);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(CustomDimensions.radiusCard)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (isToday ? 'HOY' : weekdayDay(parseDay(day.date)).toUpperCase()),
            style: CustomTypography.label.copyWith(color: fg, letterSpacing: 1.2),
          ),
          const SizedBox(height: 6),
          Text(day.label, style: CustomTypography.pageTitle.copyWith(color: fg)),
          if (day.works) ...[
            const SizedBox(height: 2),
            Text(day.shift!.hours, style: CustomTypography.body.copyWith(color: fg, fontWeight: FontWeight.w600)),
          ],
          if (day.note != null) ...[
            const SizedBox(height: 6),
            Text(day.note!, style: CustomTypography.bodySmall.copyWith(color: fg)),
          ],
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.isToday});

  final RosterDay day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final d = parseDay(day.date);
    final (bg, fg) = _colorsOf(day);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 46,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${d.day}',
                  style: CustomTypography.cardTitle.copyWith(
                    fontSize: 18,
                    height: 1,
                    color: isToday ? CustomColors.primary : CustomColors.textPrimary,
                  ),
                ),
                Text(weekdayDay(d).split(' ').first, style: CustomTypography.bodySmall),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
                      child: Text(
                        day.works && day.shift!.code.isNotEmpty ? '${day.shift!.code} · ${day.label}' : day.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CustomTypography.label.copyWith(color: fg, fontSize: 12),
                      ),
                    ),
                    if (day.source == 'swap') Text('cambio', style: CustomTypography.bodySmall),
                  ],
                ),
                if (day.note != null) ...[
                  const SizedBox(height: 4),
                  Text(day.note!, style: CustomTypography.bodySmall),
                ],
              ],
            ),
          ),
          if (day.works)
            Text(day.shift!.hours, style: CustomTypography.label.copyWith(color: CustomColors.textSecondary)),
        ],
      ),
    );
  }
}
