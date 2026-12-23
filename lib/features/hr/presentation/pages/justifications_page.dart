import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/hr/data/hr_repository.dart';
import 'package:argos_app/features/hr/models/hr.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:argos_app/features/hr/presentation/widgets/late_justification.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Llegadas tarde justificadas: el administrador y la supervisora dicen si
/// cada una es válida (hr.attendance.review).
class JustificationsPage extends ConsumerStatefulWidget {
  const JustificationsPage({super.key});

  @override
  ConsumerState<JustificationsPage> createState() => _JustificationsPageState();
}

class _JustificationsPageState extends ConsumerState<JustificationsPage> {
  var _tab = 'pending';
  String? _busy;

  Future<void> _refresh() => ref.refresh(justificationsProvider.future).then((_) {}, onError: (_) {});

  Future<void> _decide(AttendanceRecord r, {required bool accept, String note = ''}) async {
    final j = r.justification!;
    setState(() => _busy = j.id);
    try {
      await ref.read(hrRepositoryProvider).decideJustification(j.id, accept: accept, note: note, change: !j.pending);
      if (mounted) showToast(context, accept ? 'Aceptada. Le avisamos a ${r.employeeName}.' : 'No aceptada. Le avisamos a ${r.employeeName}.');
    } catch (e) {
      // Otra persona pudo decidir antes: la lista se recarga abajo.
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      await _refresh();
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _reject(AttendanceRecord r) async {
    final note = await showArgosSheet<String>(context, builder: (_) => _RejectSheet(name: r.employeeName));
    if (note != null && mounted) await _decide(r, accept: false, note: note);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(justificationsProvider);
    final data = async.valueOrNull;
    final auth = ref.watch(sessionControllerProvider);
    final me = auth is AuthSignedIn ? auth.session.user.id : null;

    Widget body;
    if (data == null && async.isLoading) {
      body = hrLoading(cards: 2);
    } else if (data == null) {
      body = hrError(async.error, _refresh);
    } else {
      final pending = _tab == 'pending';
      final list = data.items.where((r) => r.justification != null && r.justification!.pending == pending).toList();
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PeriodSwitch(
            options: [('pending', data.pending == 0 ? 'Por revisar' : 'Por revisar · ${data.pending}'), ('done', 'Revisadas')],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            EmptyState(
              icon: CustomIcons.verified,
              title: pending ? 'Nada por revisar' : 'Aún no hay revisadas',
              message: pending ? 'Cuando alguien justifique una llegada tarde, la verás aquí.' : 'Aquí quedan las que ya se decidieron.',
            )
          else
            for (final r in list) ...[
              _JustificationCard(
                record: r,
                own: r.userId == me,
                busy: _busy == r.justification!.id,
                onAccept: _busy == null ? () => _decide(r, accept: true) : null,
                onReject: _busy == null ? () => _reject(r) : null,
              ),
              const SizedBox(height: 12),
            ],
        ],
      );
    }
    return HrPage(title: 'Llegadas tarde', overline: 'Justificaciones', onRefresh: _refresh, body: body);
  }
}

class _JustificationCard extends StatelessWidget {
  const _JustificationCard({
    required this.record,
    required this.own,
    required this.busy,
    required this.onAccept,
    required this.onReject,
  });

  final AttendanceRecord record;
  final bool own;
  final bool busy;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final j = r.justification!;
    final day = DateTime.tryParse(r.date) ?? r.clockIn;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(name: r.employeeName, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.employeeName, style: CustomTypography.cardTitle.copyWith(fontSize: 16)),
                    Text(
                      [
                        weekdayDay(day),
                        if (r.scheduledStart != null) 'le tocaba ${hm(r.scheduledStart!)}',
                        'entró ${hm(r.clockIn)}',
                      ].join(' · '),
                      style: CustomTypography.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusBadge(label: lateLabel(r), variant: StatusBadgeVariant.incident),
              StatusBadge(label: j.reasonLabel),
              if (!j.pending)
                StatusBadge(
                  label: j.accepted ? 'Válida' : 'No válida',
                  variant: j.accepted ? StatusBadgeVariant.operative : StatusBadgeVariant.incident,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(j.note, style: CustomTypography.body.copyWith(color: CustomColors.textPrimary)),
          if (!j.pending) ...[
            const SizedBox(height: 8),
            Text(
              ['Decidió ${j.decidedByName ?? 'alguien que ya no está'}', if (j.decisionNote != null) j.decisionNote!].join(': '),
              style: CustomTypography.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          if (own)
            Text('Es tu justificación: la decide otra persona.', style: CustomTypography.bodySmall)
          else if (busy)
            const Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3)))
          else if (j.pending)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: CustomColors.error,
                      side: BorderSide(color: CustomColors.borderField),
                      minimumSize: const Size(0, CustomDimensions.buttonHeightSm),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CustomDimensions.radiusField)),
                      textStyle: CustomTypography.button.copyWith(fontSize: 13),
                    ),
                    child: const Text('No es válida'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: SecondaryButton(label: 'Es válida', onPressed: onAccept)),
              ],
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: j.accepted ? onReject : onAccept,
                child: Text(j.accepted ? 'Cambiar a no válida' : 'Cambiar a válida', style: CustomTypography.label.copyWith(color: CustomColors.secondary)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Pide el motivo del rechazo; lo lee el colaborador.
class _RejectSheet extends StatefulWidget {
  const _RejectSheet({required this.name});

  final String name;

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _send() {
    if (_note.text.trim().length < 3) {
      setState(() => _error = 'Escribe el motivo.');
      return;
    }
    Navigator.of(context).pop(_note.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: '¿Por qué no es válida?',
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${widget.name} va a leer lo que escribas. La llegada tarde sigue contando.', style: CustomTypography.bodySmall),
            const SizedBox(height: 12),
            AppTextField(controller: _note, hintText: 'Motivo', maxLines: 4),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: CustomTypography.bodySmall.copyWith(color: CustomColors.error)),
            ],
            const SizedBox(height: 16),
            PrimaryButton(label: 'Marcar como no válida', onPressed: _send),
          ],
        ),
      ),
    );
  }
}
