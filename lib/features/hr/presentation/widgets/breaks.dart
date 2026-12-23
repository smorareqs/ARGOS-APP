import 'package:argos_app/features/hr/models/hr.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

IconData breakIcon(String kind) => kind == 'breakfast' ? Icons.free_breakfast_rounded : Icons.restaurant_rounded;

/// Desayuno y almuerzo de hoy: empezar, marcar el regreso y cuánto tiempo
/// queda. [taken] son las pausas ya marcadas.
class BreaksCard extends StatelessWidget {
  const BreaksCard({
    super.key,
    required this.now,
    required this.allowed,
    required this.taken,
    required this.busy,
    required this.onStart,
    required this.onEnd,
  });

  final DateTime now;
  final Map<String, int> allowed;
  final List<WorkBreak> taken;
  final bool busy;
  final ValueChanged<String> onStart;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final running = taken.any((b) => b.running);
    // Una en curso se ve aunque la empresa haya desactivado esa pausa.
    final kinds = [
      for (final kind in const ['breakfast', 'lunch'])
        if (allowed.containsKey(kind) || taken.any((b) => b.kind == kind)) kind,
    ];
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, kind) in kinds.indexed) ...[
            if (i > 0) Divider(height: 1, color: CustomColors.divider, indent: 16, endIndent: 16),
            _row(kind, taken.where((b) => b.kind == kind).firstOrNull, running),
          ],
        ],
      ),
    );
  }

  Widget _row(String kind, WorkBreak? b, bool running) {
    final over = b?.overAt(now) ?? 0;
    final String detail;
    if (b == null) {
      detail = '${allowed[kind]} min';
    } else if (b.running) {
      final left = b.allowedMinutes - b.minutesAt(now);
      detail = over > 0
          ? 'Te pasaste ${durationLabel(over)}'
          : left == 0
          ? 'Ya es hora de volver'
          : 'Te quedan ${durationLabel(left)} · hasta las ${hm(b.startedAt.add(Duration(minutes: b.allowedMinutes)))}';
    } else {
      detail = '${hm(b.startedAt)} – ${hm(b.endedAt!)}';
    }
    final Widget trailing;
    if (b == null) {
      trailing = TertiaryButton(label: 'Empezar', isExpanded: false, onPressed: busy || running ? null : () => onStart(kind));
    } else if (b.running) {
      trailing = SecondaryButton(label: 'Ya regresé', isExpanded: false, onPressed: busy ? null : onEnd);
    } else {
      trailing = BreakBadge(b);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(breakIcon(kind), size: 22, color: over > 0 ? CustomColors.warning : CustomColors.secondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(breakLabel(kind), style: CustomTypography.cardTitle.copyWith(fontSize: 16)),
                Text(
                  detail,
                  style: CustomTypography.bodySmall.copyWith(
                    color: b != null && b.running && over > 0 ? CustomColors.warning : CustomColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing,
        ],
      ),
    );
  }
}

/// Resultado de una pausa terminada.
class BreakBadge extends StatelessWidget {
  const BreakBadge(this.data, {super.key});

  final WorkBreak data;

  @override
  Widget build(BuildContext context) {
    if (data.unfinished) return const StatusBadge(label: 'Sin regreso', variant: StatusBadgeVariant.incident);
    if (data.overMinutes > 0) return StatusBadge(label: '${data.overMinutes} min de más', variant: StatusBadgeVariant.incident);
    return StatusBadge(label: '${data.minutes ?? 0} min', variant: StatusBadgeVariant.operative);
  }
}

/// Las pausas de un marcaje, una por línea: "Almuerzo 12:00 – 12:35 · 5 min de más".
class BreaksSummary extends StatelessWidget {
  const BreaksSummary({super.key, required this.breaks, required this.now});

  final List<WorkBreak> breaks;
  final DateTime now;

  String _text(WorkBreak b) {
    if (b.unfinished) return '${b.label} ${hm(b.startedAt)} · sin regreso';
    final over = b.overAt(now);
    final extra = over > 0 ? ' · ${durationLabel(over)} de más' : '';
    if (b.running) return '${b.label} desde ${hm(b.startedAt)} · ${durationLabel(b.minutesAt(now))}$extra';
    return '${b.label} ${hm(b.startedAt)} – ${hm(b.endedAt!)}${over > 0 ? extra : ' · ${durationLabel(b.minutes ?? 0)}'}';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final b in breaks)
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Row(
            children: [
              Icon(
                breakIcon(b.kind),
                size: 14,
                color: b.unfinished || b.overAt(now) > 0 ? CustomColors.warning : CustomColors.textMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _text(b),
                  style: CustomTypography.bodySmall.copyWith(
                    color: b.unfinished || b.overAt(now) > 0 ? CustomColors.warning : CustomColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
