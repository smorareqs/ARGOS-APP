import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/hospitality/models/hospitality.dart' show parseDay;
import 'package:argos_app/features/hr/data/staff_repository.dart';
import 'package:argos_app/features/hr/models/hr.dart' show dayMonth, weekdayDay;
import 'package:argos_app/features/hr/models/staff.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _day(String iso) => dayMonth(parseDay(iso));

String _range(EmployeeRequest r) {
  if (r.type == 'shift_swap') {
    return 'Das el ${_day(r.startsOn)}${r.peerDate == null ? '' : ' · tomas el ${_day(r.peerDate!)}'}';
  }
  final hours = r.startTime == null ? '' : ' · ${r.startTime}–${r.endTime ?? ''}';
  return r.endsOn == r.startsOn ? '${_day(r.startsOn)}$hours' : '${_day(r.startsOn)} – ${_day(r.endsOn)}';
}

StatusBadge _badge(EmployeeRequest r) => StatusBadge(
  label: r.statusLabel,
  variant: switch (r.status) {
    'approved' => StatusBadgeVariant.operative,
    'rejected' || 'cancelled' => StatusBadgeVariant.incident,
    'pending' => StatusBadgeVariant.inProgress,
    _ => StatusBadgeVariant.pending,
  },
);

/// B · Mis solicitudes: vacaciones, permisos y cambios de turno. Quien
/// aprueba (ama de llaves, jefe de mantenimiento, supervisión) ve arriba las
/// de su área que esperan respuesta.
class RequestsPage extends ConsumerWidget {
  const RequestsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mineAsync = ref.watch(myRequestsProvider);
    final team = ref.watch(teamRequestsProvider).valueOrNull ?? const <EmployeeRequest>[];
    final mine = mineAsync.valueOrNull;
    Future<void> refresh() async {
      ref.invalidate(teamRequestsProvider);
      await ref.refresh(myRequestsProvider.future).then((_) {}, onError: (_) {});
    }

    Widget body;
    if (mine == null && mineAsync.isLoading) {
      body = hrLoading(cards: 3, first: 90);
    } else if (mine == null) {
      body = hrError(mineAsync.error, refresh);
    } else {
      final toAnswer = mine.where((r) => r.canRespond).toList();
      final own = mine.where((r) => !r.canRespond).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final toApprove = team.where((r) => r.canApprove && !mine.any((m) => m.id == r.id)).toList();
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PrimaryButton(
            label: 'Nueva solicitud',
            trailingIcon: CustomIcons.add,
            onPressed: () => context.push('/hr/requests/new'),
          ),
          if (toApprove.isNotEmpty) ...[
            const SizedBox(height: 20),
            SectionHeader(title: 'Por aprobar · ${toApprove.length}'),
            const SizedBox(height: 8),
            for (final r in toApprove) _RequestCard(request: r, showName: true),
          ],
          if (toAnswer.isNotEmpty) ...[
            const SizedBox(height: 20),
            SectionHeader(title: 'Te piden cambiar turno · ${toAnswer.length}'),
            const SizedBox(height: 8),
            for (final r in toAnswer) _RequestCard(request: r, showName: true),
          ],
          const SizedBox(height: 20),
          const SectionHeader(title: 'Mis solicitudes'),
          const SizedBox(height: 8),
          if (own.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: EmptyState(
                icon: CustomIcons.calendar,
                title: 'Sin solicitudes',
                message: 'Pide vacaciones, un permiso o un cambio de turno desde aquí.',
              ),
            )
          else
            for (final r in own) _RequestCard(request: r),
        ],
      );
    }
    return HrPage(title: 'Solicitudes', overline: 'Vacaciones y permisos', onRefresh: refresh, body: body);
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, this.showName = false});

  final EmployeeRequest request;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final r = request;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: () => context.push('/hr/requests/${r.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    showName ? '${r.employeeName} · ${r.typeLabel.toLowerCase()}' : r.typeLabel,
                    style: CustomTypography.cardTitle.copyWith(fontSize: 16),
                  ),
                ),
                _badge(r),
              ],
            ),
            const SizedBox(height: 6),
            Text(_range(r), style: CustomTypography.body.copyWith(color: CustomColors.textBody)),
            if (r.type != 'shift_swap' && r.days > 0) ...[
              const SizedBox(height: 4),
              Text(daysLabel(r.days), style: CustomTypography.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

/// Detalle de una solicitud con lo que se puede hacer con ella.
class RequestDetailPage extends ConsumerStatefulWidget {
  const RequestDetailPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<RequestDetailPage> createState() => _RequestDetailPageState();
}

class _RequestDetailPageState extends ConsumerState<RequestDetailPage> {
  final _note = TextEditingController();
  String? _busy;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _run(String key, Future<EmployeeRequest> Function(StaffRepository repo) fn, String done) async {
    setState(() => _busy = key);
    try {
      await fn(ref.read(staffRepositoryProvider));
      ref
        ..invalidate(requestDetailProvider(widget.id))
        ..invalidate(myRequestsProvider)
        ..invalidate(teamRequestsProvider)
        ..invalidate(myRosterProvider);
      if (mounted) showToast(context, done);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(requestDetailProvider(widget.id));
    final r = async.valueOrNull;
    if (r == null) {
      return HrPage(
        title: 'Solicitud',
        body: async.hasError
            ? hrError(async.error, () => ref.refresh(requestDetailProvider(widget.id).future).then((_) {}, onError: (_) {}))
            : hrLoading(cards: 2),
      );
    }

    final canNote = r.canApprove || r.canReject || r.canRespond;
    Widget? footer;
    if (r.canRespond) {
      footer = Row(
        children: [
          Expanded(
            child: SecondaryButton(
              label: 'No puedo',
              onPressed: _busy != null ? null : () => _run('no', (s) => s.respond(r.id, accept: false, note: _note.text), 'Le avisamos que no puedes.'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PrimaryButton(
              label: 'Acepto el cambio',
              isLoading: _busy == 'yes',
              onPressed: _busy != null ? null : () => _run('yes', (s) => s.respond(r.id, accept: true, note: _note.text), 'Listo. Ahora lo aprueba tu jefe de área.'),
            ),
          ),
        ],
      );
    } else if (r.canApprove || r.canReject) {
      footer = Row(
        children: [
          if (r.canReject)
            Expanded(
              child: SecondaryButton(
                label: 'Rechazar',
                onPressed: _busy != null
                    ? null
                    : () {
                        if (_note.text.trim().isEmpty) {
                          showToast(context, 'Escribe el motivo para rechazarla.');
                          return;
                        }
                        _run('reject', (s) => s.reject(r.id, _note.text), 'Solicitud rechazada.');
                      },
              ),
            ),
          if (r.canReject && r.canApprove) const SizedBox(width: 10),
          if (r.canApprove)
            Expanded(
              child: PrimaryButton(
                label: 'Aprobar',
                isLoading: _busy == 'approve',
                onPressed: _busy != null ? null : () => _run('approve', (s) => s.approve(r.id, note: _note.text), 'Solicitud aprobada.'),
              ),
            ),
        ],
      );
    } else if (r.canCancel) {
      footer = SecondaryButton(
        label: 'Cancelar solicitud',
        onPressed: _busy != null ? null : () => _run('cancel', (s) => s.cancel(r.id), 'Solicitud cancelada.'),
      );
    }

    String? reason;
    if (r.leaveReason != null) {
      reason = ref.watch(leaveReasonsProvider).valueOrNull?.where((x) => x.reason == r.leaveReason).firstOrNull?.label;
    }

    return DetailScaffold(
      title: r.typeLabel,
      overline: 'Solicitud #${r.number}',
      subtitle: r.employeeName,
      status: _badge(r),
      onBack: () => context.pop(),
      footer: footer,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Line(icon: CustomIcons.calendar, text: _range(r)),
              if (r.type != 'shift_swap' && r.days > 0) _Line(icon: CustomIcons.time, text: daysLabel(r.days)),
              if (r.peerName != null) _Line(icon: CustomIcons.team, text: 'Con ${r.peerName}'),
              if (reason != null) _Line(icon: CustomIcons.info, text: reason),
              if (r.withPay != null) _Line(icon: CustomIcons.info, text: r.withPay! ? 'Con goce de salario' : 'Sin goce de salario'),
              if (r.note != null) ...[
                const SizedBox(height: 8),
                Text(r.note!, style: CustomTypography.body.copyWith(color: CustomColors.textBody)),
              ],
            ],
          ),
        ),
        if (r.decidedBy != null || r.decisionNote != null) ...[
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    if (r.decidedBy != null) 'Respondió ${r.decidedBy}',
                    if (r.decidedAt != null) dayMonth(r.decidedAt!),
                  ].join(' · '),
                  style: CustomTypography.label.copyWith(color: CustomColors.textPrimary),
                ),
                if (r.decisionNote != null) ...[
                  const SizedBox(height: 6),
                  Text(r.decisionNote!, style: CustomTypography.bodySmall.copyWith(color: CustomColors.textBody)),
                ],
              ],
            ),
          ),
        ],
        if (canNote) ...[
          const SizedBox(height: 14),
          AppCard(
            child: LabeledField(
              label: r.canReject ? 'Nota (obligatoria para rechazar)' : 'Nota (opcional)',
              field: AppTextField(controller: _note, hintText: 'Escribe una nota', maxLines: 3),
            ),
          ),
        ],
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Icon(icon, size: 16, color: CustomColors.textSecondary),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: CustomTypography.body.copyWith(color: CustomColors.textPrimary))),
      ],
    ),
  );
}

/// Formulario de una solicitud nueva.
class NewRequestPage extends ConsumerStatefulWidget {
  const NewRequestPage({super.key});

  @override
  ConsumerState<NewRequestPage> createState() => _NewRequestPageState();
}

class _NewRequestPageState extends ConsumerState<NewRequestPage> {
  var _type = 'vacation';
  late DateTime _from = DateTime.now().add(const Duration(days: 1));
  late DateTime _to = _from;
  late DateTime _peerDate = _from;
  String? _reason;
  var _byHours = false;
  TimeOfDay _start = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 12, minute: 0);
  String? _peer;
  final _note = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      locale: const Locale('es'),
    );
  }

  String _hm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _send() async {
    if (_type == 'leave' && _reason == null) {
      showToast(context, 'Elige el motivo del permiso.');
      return;
    }
    if (_type == 'shift_swap' && _peer == null) {
      showToast(context, 'Elige con quién quieres cambiar.');
      return;
    }
    final body = <String, dynamic>{
      'type': _type,
      'starts_on': _iso(_from),
      if (_type != 'shift_swap' && !_byHours) 'ends_on': _iso(_to.isBefore(_from) ? _from : _to),
      if (_type == 'leave') 'leave_reason': _reason,
      if (_type == 'leave' && _byHours) ...{'start_time': _hm(_start), 'end_time': _hm(_end)},
      if (_type == 'shift_swap') ...{'peer_employee_id': _peer, 'peer_date': _iso(_peerDate)},
      if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
    };
    setState(() => _busy = true);
    try {
      final r = await ref.read(staffRepositoryProvider).createRequest(body);
      ref
        ..invalidate(myRequestsProvider)
        ..invalidate(vacationBalanceProvider);
      if (!mounted) return;
      showToast(
        context,
        r.status == 'awaiting_peer' ? 'Enviada. Primero la acepta tu compañero.' : 'Enviada. Te avisamos cuando la respondan.',
      );
      context.pop();
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _dateField(String label, DateTime value, ValueChanged<DateTime> onPicked) => LabeledField(
    label: label,
    field: AppCard(
      onTap: () async {
        final d = await _pick(value);
        if (d != null) onPicked(d);
      },
      child: Row(
        children: [
          Icon(CustomIcons.calendar, size: 18, color: CustomColors.textSecondary),
          const SizedBox(width: 10),
          Text('${weekdayDay(value)} · ${dayMonth(value)}', style: CustomTypography.body.copyWith(color: CustomColors.textPrimary)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final balance = _type == 'vacation' ? ref.watch(vacationBalanceProvider).valueOrNull : null;
    final reasons = _type == 'leave' ? ref.watch(leaveReasonsProvider).valueOrNull ?? const <LeaveReason>[] : const <LeaveReason>[];
    final coworkers = _type == 'shift_swap' ? ref.watch(coworkersProvider(_iso(_peerDate))) : null;

    return HrPage(
      title: 'Nueva solicitud',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          FilterChips<String>(
            padding: EdgeInsets.zero,
            options: [for (final e in requestTypeLabels.entries) FilterOption(value: e.key, label: e.value)],
            selected: {_type},
            onChanged: (s) => setState(() {
              if (s.isNotEmpty) _type = s.first;
            }),
          ),
          const SizedBox(height: 16),
          if (balance != null) ...[
            DetailBanner(
              icon: CustomIcons.info,
              message: 'Tienes ${daysLabel(balance.available)} disponibles'
                  '${balance.pending > 0 ? ' (${daysLabel(balance.pending)} en solicitudes por aprobar)' : ''}.',
            ),
            const SizedBox(height: 14),
          ],
          if (_type == 'shift_swap') ...[
            _dateField('Día que das', _from, (d) => setState(() => _from = d)),
            const SizedBox(height: 14),
            _dateField('Día que tomas de tu compañero', _peerDate, (d) => setState(() {
              _peerDate = d;
              _peer = null;
            })),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Compañero',
              field: switch (coworkers) {
                AsyncValue(:final valueOrNull?) when valueOrNull.isEmpty => Text(
                  'Nadie de tu área tiene turno ese día.',
                  style: CustomTypography.bodySmall,
                ),
                AsyncValue(:final valueOrNull?) => AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final c in valueOrNull)
                        ListTile(
                          enabled: c.shift != null,
                          onTap: () => setState(() => _peer = c.employeeId),
                          trailing: _peer == c.employeeId ? Icon(CustomIcons.check, color: CustomColors.primary) : null,
                          title: Text(c.fullName, style: CustomTypography.body.copyWith(color: CustomColors.textPrimary)),
                          subtitle: Text(
                            c.shift == null ? 'Descansa ese día' : '${c.shift!.label} · ${c.shift!.hours}',
                            style: CustomTypography.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
                AsyncValue(:final error?) => Text(errorMessage(error), style: CustomTypography.bodySmall),
                _ => const LinearProgressIndicator(minHeight: 2),
              },
            ),
          ] else ...[
            if (_type == 'leave') ...[
              LabeledField(
                label: 'Motivo',
                field: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in reasons)
                      ChoiceChip(
                        label: Text(r.label),
                        selected: _reason == r.reason,
                        onSelected: (_) => setState(() => _reason = r.reason),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _byHours,
                activeThumbColor: CustomColors.primary,
                title: Text('Solo unas horas', style: CustomTypography.body.copyWith(color: CustomColors.textPrimary)),
                onChanged: (v) => setState(() => _byHours = v),
              ),
              const SizedBox(height: 6),
            ],
            _dateField(_byHours ? 'Día' : 'Desde', _from, (d) => setState(() {
              _from = d;
              if (_to.isBefore(d)) _to = d;
            })),
            const SizedBox(height: 14),
            if (_byHours)
              Row(
                children: [
                  for (final (label, isStart) in [('De', true), ('A', false)]) ...[
                    Expanded(
                      child: LabeledField(
                        label: label,
                        field: AppCard(
                          onTap: () async {
                            final t = await showTimePicker(context: context, initialTime: isStart ? _start : _end);
                            if (t != null) setState(() => isStart ? _start = t : _end = t);
                          },
                          child: Text(_hm(isStart ? _start : _end), style: CustomTypography.body.copyWith(color: CustomColors.textPrimary)),
                        ),
                      ),
                    ),
                    if (isStart) const SizedBox(width: 10),
                  ],
                ],
              )
            else
              _dateField('Hasta', _to.isBefore(_from) ? _from : _to, (d) => setState(() => _to = d)),
          ],
          const SizedBox(height: 14),
          LabeledField(
            label: 'Nota (opcional)',
            field: AppTextField(controller: _note, hintText: 'Algo que deba saber quien aprueba', maxLines: 3),
          ),
          const SizedBox(height: 22),
          PrimaryButton(label: 'Enviar solicitud', isLoading: _busy, onPressed: _busy ? null : _send),
        ],
      ),
    );
  }
}
