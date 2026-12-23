import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/hr/data/staff_repository.dart';
import 'package:argos_app/features/hr/models/staff.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// De lunes a domingo, con el número que usa el servidor (0 = domingo).
const _days = [(1, 'Lunes'), (2, 'Martes'), (3, 'Miércoles'), (4, 'Jueves'), (5, 'Viernes'), (6, 'Sábado'), (0, 'Domingo')];

/// "Lun a Vie · 07:00 – 15:00", "Lun, Mié · 07:00 – 15:00" u "Horario variado".
String scheduleSummary(List<ScheduleBlock> schedule) {
  if (schedule.isEmpty) return 'Sin horario';
  final byDay = [
    for (final (i, (n, name)) in _days.indexed)
      if (schedule.any((b) => b.weekday == n))
        (i, name.substring(0, 3), schedule.where((b) => b.weekday == n).map((b) => '${b.startsAt} – ${b.endsAt}').join(' y ')),
  ];
  final first = byDay.first, last = byDay.last;
  final inRow = last.$1 - first.$1 == byDay.length - 1;
  final names = byDay.length > 2 && inRow ? '${first.$2} a ${last.$2}' : byDay.map((d) => d.$2).join(', ');
  return '$names · ${byDay.every((d) => d.$3 == first.$3) ? first.$3 : 'horas distintas por día'}';
}

/// Horarios del personal: quién trabaja qué días y a qué horas.
class SchedulesPage extends ConsumerWidget {
  const SchedulesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(staffListProvider);
    final people = async.valueOrNull;
    Future<void> refresh() => ref.refresh(staffListProvider.future).then((_) {}, onError: (_) {});

    final Widget body;
    if (people == null && async.isLoading) {
      body = hrLoading(first: 74);
    } else if (people == null) {
      body = hrError(async.error, refresh);
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (people.isEmpty)
            const EmptyState(
              icon: CustomIcons.people,
              title: 'Aún no hay personal',
              message: 'Primero crea la ficha de cada colaborador en la web.',
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, p) in people.indexed) ...[
                    if (i > 0) Divider(height: 1, color: CustomColors.divider),
                    AppListTile(
                      leading: Avatar(name: p.fullName, size: 40),
                      title: p.fullName,
                      subtitle: p.rotating ? 'Turnos rotativos' : scheduleSummary(p.schedule),
                      onTap: () => context.push('/schedules/${p.id}'),
                    ),
                  ],
                ],
              ),
            ),
        ],
      );
    }
    return HrPage(title: 'Horarios', overline: 'Personal', onRefresh: refresh, body: body);
  }
}

/// Horario semanal de una persona: qué días trabaja y de qué hora a qué hora.
class ScheduleEditorPage extends ConsumerStatefulWidget {
  const ScheduleEditorPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ScheduleEditorPage> createState() => _ScheduleEditorPageState();
}

class _ScheduleEditorPageState extends ConsumerState<ScheduleEditorPage> {
  /// null hasta que se cambia algo.
  List<ScheduleBlock>? _draft;
  var _saving = false;

  Future<void> _pick(List<ScheduleBlock> blocks, ScheduleBlock b, {required bool start}) async {
    final parts = (start ? b.startsAt : b.endsAt).split(':').map(int.parse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
      cancelText: 'Cancelar',
      confirmText: 'Listo',
      helpText: start ? 'Hora de entrada' : 'Hora de salida',
    );
    if (picked == null || !mounted) return;
    final time = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    final changed = (weekday: b.weekday, startsAt: start ? time : b.startsAt, endsAt: start ? b.endsAt : time);
    setState(() => _draft = [for (final x in blocks) x == b ? changed : x]);
  }

  void _toggle(List<ScheduleBlock> blocks, int day, bool on) {
    // Un día nuevo empieza con las horas de otro que ya esté puesto.
    final like = blocks.firstOrNull;
    setState(
      () => _draft = on
          ? [...blocks, (weekday: day, startsAt: like?.startsAt ?? '07:00', endsAt: like?.endsAt ?? '15:00')]
          : blocks.where((b) => b.weekday != day).toList(),
    );
  }

  void _copy(List<ScheduleBlock> blocks, int day) {
    final source = blocks.where((b) => b.weekday == day).toList();
    final days = {for (final b in blocks) b.weekday};
    setState(
      () => _draft = [
        for (final d in days)
          for (final b in source) (weekday: d, startsAt: b.startsAt, endsAt: b.endsAt),
      ],
    );
  }

  Future<void> _save(StaffMember p) async {
    setState(() => _saving = true);
    try {
      await ref.read(staffRepositoryProvider).setSchedule(p.id, _draft!);
      ref.invalidate(staffListProvider);
      if (!mounted) return;
      showToast(context, 'Horario de ${p.fullName} guardado.');
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(context, errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(staffListProvider);
    final person = async.valueOrNull?.where((p) => p.id == widget.id).firstOrNull;
    if (person == null) {
      return HrPage(
        title: 'Horario',
        body: async.isLoading ? hrLoading() : hrError(async.error ?? 'No encontramos a esta persona.', () => ref.refresh(staffListProvider.future)),
      );
    }
    final blocks = _draft ?? person.schedule;
    // Con HH:MM el orden del texto es el de la hora.
    final wrong = {
      for (final b in blocks)
        if (b.startsAt.compareTo(b.endsAt) >= 0) b.weekday,
    };
    final firstDay = _days.map((d) => d.$1).where((d) => blocks.any((b) => b.weekday == d)).firstOrNull;

    return FormScaffold(
      title: person.fullName,
      subtitle: [if (person.position.isNotEmpty) person.position, 'Horario semanal'].join(' · '),
      onBack: () => context.pop(),
      footer: PrimaryButton(
        label: 'Guardar horario',
        isLoading: _saving,
        onPressed: _draft == null || wrong.isNotEmpty || _saving ? null : () => _save(person),
      ),
      children: [
        if (person.rotating) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: CustomColors.warningSoft, borderRadius: BorderRadius.circular(CustomDimensions.radiusCard)),
            child: Text(
              'Esta persona tiene turnos rotativos, y esos mandan. Este horario solo vale si le quitas la rotación en la web.',
              style: CustomTypography.bodySmall.copyWith(color: CustomColors.textPrimary),
            ),
          ),
          const SizedBox(height: 16),
        ],
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, (n, name)) in _days.indexed) ...[
                if (i > 0) Divider(height: 1, color: CustomColors.divider),
                _DayRow(
                  name: name,
                  blocks: blocks.where((b) => b.weekday == n).toList(),
                  wrong: wrong.contains(n),
                  onToggle: (on) => _toggle(_draft ?? person.schedule, n, on),
                  onStart: (b) => _pick(_draft ?? person.schedule, b, start: true),
                  onEnd: (b) => _pick(_draft ?? person.schedule, b, start: false),
                ),
              ],
            ],
          ),
        ),
        if (firstDay != null && {for (final b in blocks) b.weekday}.length > 1) ...[
          const SizedBox(height: 14),
          TertiaryButton(
            label: 'Usar las horas del ${_days.firstWhere((d) => d.$1 == firstDay).$2.toLowerCase()} en todos',
            onPressed: () => _copy(blocks, firstDay),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Con este horario se sabe quién llega tarde. Los turnos que se arman en la web para un día mandan sobre él, '
          'y ahí se ponen también los que pasan de la medianoche.',
          style: CustomTypography.bodySmall,
        ),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.name,
    required this.blocks,
    required this.wrong,
    required this.onToggle,
    required this.onStart,
    required this.onEnd,
  });

  final String name;
  final List<ScheduleBlock> blocks;
  final bool wrong;
  final ValueChanged<bool> onToggle;
  final ValueChanged<ScheduleBlock> onStart;
  final ValueChanged<ScheduleBlock> onEnd;

  @override
  Widget build(BuildContext context) {
    Widget time(String value, String label, VoidCallback onTap) => Semantics(
      button: true,
      label: '$label del ${name.toLowerCase()}',
      child: InkWell(
        borderRadius: BorderRadius.circular(CustomDimensions.radiusField),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(CustomDimensions.radiusField),
            border: Border.all(color: wrong ? CustomColors.warning : CustomColors.borderField),
          ),
          child: Text(value, style: CustomTypography.label.copyWith(color: CustomColors.textPrimary)),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          SizedBox(width: 84, child: Text(name, style: CustomTypography.body.copyWith(color: CustomColors.textPrimary))),
          Expanded(
            child: blocks.isEmpty
                ? Text('Descanso', style: CustomTypography.bodySmall.copyWith(color: CustomColors.textMuted))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, b) in blocks.indexed)
                        Padding(
                          padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                          // Con letra grande, la salida baja a la línea siguiente.
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              time(b.startsAt, 'Entrada', () => onStart(b)),
                              Text('–', style: CustomTypography.bodySmall),
                              time(b.endsAt, 'Salida', () => onEnd(b)),
                            ],
                          ),
                        ),
                      if (wrong)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'La salida va después de la entrada',
                            style: CustomTypography.bodySmall.copyWith(color: CustomColors.warning),
                          ),
                        ),
                    ],
                  ),
          ),
          AppToggle(value: blocks.isNotEmpty, semanticLabel: 'Trabaja el ${name.toLowerCase()}', onChanged: onToggle),
        ],
      ),
    );
  }
}
