import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/hr/data/hr_repository.dart';
import 'package:argos_app/features/hr/models/hr.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "25 min tarde" o "Tarde" si no se sabe cuánto.
String lateLabel(AttendanceRecord r) => r.minutesLate == null ? 'Tarde' : '${durationLabel(r.minutesLate!)} tarde';

/// Pregunta por qué llegó tarde. Devuelve true si envió la justificación.
Future<bool> showJustifySheet(BuildContext context, AttendanceRecord record) async =>
    await showArgosSheet<bool>(context, builder: (_) => JustifySheet(record: record)) ?? false;

class JustifySheet extends ConsumerStatefulWidget {
  const JustifySheet({super.key, required this.record});

  final AttendanceRecord record;

  @override
  ConsumerState<JustifySheet> createState() => _JustifySheetState();
}

class _JustifySheetState extends ConsumerState<JustifySheet> {
  late String? _reason = widget.record.justification?.reason;
  late final _note = TextEditingController(text: widget.record.justification?.note);
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null) {
      setState(() => _error = 'Elige un motivo.');
      return;
    }
    if (_note.text.trim().length < 5) {
      setState(() => _error = 'Cuenta en pocas palabras qué pasó.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(hrRepositoryProvider).justify(widget.record.id, reason: reason, note: _note.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    final start = r.scheduledStart;
    return SheetScaffold(
      title: '¿Por qué llegaste tarde?',
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [
                'Tu entrada ya quedó registrada a las ${hm(r.clockIn)}',
                if (start != null && r.minutesLate != null) ' y te tocaba a las ${hm(start)} (${lateLabel(r)})',
                '. Tu justificación le llega al administrador y a tu supervisora.',
              ].join(),
              style: CustomTypography.bodySmall,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in lateReasons.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _reason == e.key,
                    showCheckmark: false,
                    selectedColor: CustomColors.primary,
                    backgroundColor: CustomColors.surface,
                    side: BorderSide(color: _reason == e.key ? CustomColors.primary : CustomColors.borderField),
                    shape: const StadiumBorder(),
                    labelStyle: CustomTypography.label.copyWith(color: _reason == e.key ? CustomColors.onPrimary : CustomColors.textPrimary),
                    onSelected: _busy ? null : (_) => setState(() => _reason = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            AppTextField(controller: _note, hintText: 'Cuenta qué pasó', maxLines: 4, enabled: !_busy),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: CustomTypography.bodySmall.copyWith(color: CustomColors.error)),
            ],
            const SizedBox(height: 16),
            PrimaryButton(label: 'Enviar justificación', isLoading: _busy, onPressed: _send),
            const SizedBox(height: 4),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: Text('Ahora no', style: CustomTypography.label.copyWith(color: CustomColors.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Recordatorio en Asistencia: una llegada tarde que aún se puede justificar.
class LatePrompt extends StatelessWidget {
  const LatePrompt({super.key, required this.record, required this.onTap});

  final AttendanceRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final day = DateTime.tryParse(record.date) ?? record.clockIn;
    final today = DateUtils.isSameDay(day, DateTime.now());
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(CustomIcons.alarm, size: 22, color: CustomColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${today ? 'Hoy' : 'El ${dayMonth(day)}'} entraste ${lateLabel(record)}',
                  style: CustomTypography.cardTitle.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text('Si hubo un motivo, justifícalo aquí.', style: CustomTypography.bodySmall),
              ],
            ),
          ),
          Icon(CustomIcons.chevronRight, color: CustomColors.textMuted),
        ],
      ),
    );
  }
}

/// En el historial: lo que escribió, la respuesta y el botón que toque.
class JustificationStatus extends StatelessWidget {
  const JustificationStatus({super.key, required this.record, required this.onJustify});

  final AttendanceRecord record;
  final VoidCallback onJustify;

  @override
  Widget build(BuildContext context) {
    final j = record.justification;
    final link = record.canJustify
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onJustify,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                j == null ? 'Justificar' : 'Corregir justificación',
                style: CustomTypography.label.copyWith(color: CustomColors.secondary),
              ),
            ),
          )
        : null;
    if (j == null) return Semantics(button: true, child: link);
    final answer = j.pending
        ? 'En revisión'
        : [
            j.accepted ? 'Aceptada' : 'No aceptada',
            if (j.decidedByName != null) ' por ${j.decidedByName}',
            if (j.decisionNote != null) ': ${j.decisionNote}',
          ].join();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${j.reasonLabel}: ${j.note}', style: CustomTypography.bodySmall),
        const SizedBox(height: 2),
        Text(
          answer,
          style: CustomTypography.bodySmall.copyWith(
            fontWeight: FontWeight.w700,
            color: j.pending
                ? CustomColors.textSecondary
                : j.accepted
                ? CustomColors.success
                : CustomColors.error,
          ),
        ),
        ?link,
      ],
    );
  }
}
