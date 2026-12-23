import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/hospitality/models/hospitality.dart' show parseDay;
import 'package:argos_app/features/hr/data/staff_repository.dart';
import 'package:argos_app/features/hr/models/hr.dart' show dayMonth;
import 'package:argos_app/features/hr/models/staff.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

String _date(String iso) {
  final d = parseDay(iso);
  return d.year == 1970 ? iso : '${dayMonth(d)} ${d.year}';
}

String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Color _tone(String? tone) => switch (tone) {
  'success' => CustomColors.success,
  'warning' => CustomColors.warning,
  'danger' => CustomColors.error,
  _ => CustomColors.primary,
};

bool _canEvaluate(WidgetRef ref) {
  final state = ref.watch(sessionControllerProvider);
  final perms = state is AuthSignedIn ? state.session.permissions : const <String>{};
  return perms.contains('hr.evaluations.team') || perms.contains('hr.evaluations.manage');
}

/// Resultado: puntaje, porcentaje y nivel.
class _ScoreBox extends StatelessWidget {
  const _ScoreBox({required this.score, required this.max, required this.percent, this.label, this.tone});

  final int score;
  final int max;
  final int percent;
  final String? label;
  final String? tone;

  @override
  Widget build(BuildContext context) {
    final color = _tone(tone);
    return Container(
      constraints: const BoxConstraints(maxWidth: 120),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$score/$max', style: CustomTypography.cardTitle.copyWith(color: color, fontSize: 17)),
          Text(
            label ?? '$percent %',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CustomTypography.label.copyWith(color: color, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// B · Evaluaciones: las mías (compartidas) con su acuse y, para quien
/// evalúa, las de su área y el botón para llenar una nueva.
class EvaluationsPage extends ConsumerWidget {
  const EvaluationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canEvaluate = _canEvaluate(ref);
    final provider = canEvaluate ? teamEvaluationsProvider : myEvaluationsProvider;
    final async = ref.watch(provider);
    final list = async.valueOrNull;
    Future<void> refresh() => ref.refresh(provider.future).then((_) {}, onError: (_) {});

    Widget body;
    if (list == null && async.isLoading) {
      body = hrLoading(cards: 3, first: 90);
    } else if (list == null) {
      body = hrError(async.error, refresh);
    } else {
      final sorted = [...list]
        ..sort((a, b) => a.pendingAck == b.pendingAck ? b.evaluatedOn.compareTo(a.evaluatedOn) : (a.pendingAck ? -1 : 1));
      final pending = sorted.where((e) => e.pendingAck).length;
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (canEvaluate) ...[
            PrimaryButton(label: 'Evaluar a alguien', trailingIcon: CustomIcons.add, onPressed: () => context.push('/evaluations/new')),
            const SizedBox(height: 16),
          ],
          if (pending > 0) ...[
            DetailBanner(
              icon: CustomIcons.info,
              message: pending == 1 ? 'Tienes 1 evaluación por leer. Da tu acuse.' : 'Tienes $pending evaluaciones por leer. Da tu acuse.',
            ),
            const SizedBox(height: 14),
          ],
          if (sorted.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 30),
              child: EmptyState(icon: CustomIcons.verified, title: 'Sin evaluaciones', message: 'Cuando te evalúen las verás aquí.'),
            )
          else
            for (final e in sorted)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  onTap: () => context.push('/evaluations/${e.id}'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.templateName, style: CustomTypography.cardTitle.copyWith(fontSize: 16)),
                            const SizedBox(height: 4),
                            Text(
                              [if (canEvaluate) e.employeeName, _date(e.evaluatedOn)].join(' · '),
                              style: CustomTypography.bodySmall,
                            ),
                            if (e.pendingAck) ...[
                              const SizedBox(height: 6),
                              const StatusBadge(label: 'Por dar acuse', variant: StatusBadgeVariant.inProgress),
                            ] else if (canEvaluate && !e.shared) ...[
                              const SizedBox(height: 6),
                              const StatusBadge(label: 'Interna'),
                            ],
                          ],
                        ),
                      ),
                      _ScoreBox(score: e.score, max: e.maxScore, percent: e.percent, label: e.resultLabel, tone: e.resultTone),
                    ],
                  ),
                ),
              ),
        ],
      );
    }
    return HrPage(title: 'Evaluaciones', overline: 'Desempeño', onRefresh: refresh, body: body);
  }
}

/// Ficha de una evaluación, pintada con el formato que tenía al evaluar.
class EvaluationDetailPage extends ConsumerStatefulWidget {
  const EvaluationDetailPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<EvaluationDetailPage> createState() => _EvaluationDetailPageState();
}

class _EvaluationDetailPageState extends ConsumerState<EvaluationDetailPage> {
  final _note = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _ack() async {
    setState(() => _busy = true);
    try {
      await ref.read(staffRepositoryProvider).acknowledgeEvaluation(widget.id, _note.text);
      ref
        ..invalidate(evaluationDetailProvider(widget.id))
        ..invalidate(myEvaluationsProvider)
        ..invalidate(teamEvaluationsProvider);
      if (mounted) showToast(context, 'Listo. Quedó registrado que la leíste.');
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(evaluationDetailProvider(widget.id));
    final e = async.valueOrNull;
    if (e == null) {
      return HrPage(
        title: 'Evaluación',
        body: async.hasError
            ? hrError(async.error, () => ref.refresh(evaluationDetailProvider(widget.id).future).then((_) {}, onError: (_) {}))
            : hrLoading(cards: 2),
      );
    }
    final def = e.definition;
    final answers = {for (final a in e.answers) a.itemId: a};

    return DetailScaffold(
      title: e.templateName,
      overline: _date(e.evaluatedOn),
      subtitle: [e.employeeName, if (e.evaluatorName != null) 'evaluó ${e.evaluatorName}'].join(' · '),
      onBack: () => context.pop(),
      footer: e.pendingAck
          ? PrimaryButton(label: 'Dar acuse', trailingIcon: CustomIcons.check, isLoading: _busy, onPressed: _busy ? null : _ack)
          : null,
      children: [
        AppCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('RESULTADO', style: CustomTypography.label.copyWith(color: CustomColors.textMuted, letterSpacing: 1.1)),
                    const SizedBox(height: 4),
                    Text(
                      e.resultLabel ?? '${e.percent} %',
                      style: CustomTypography.pageTitle.copyWith(color: _tone(e.resultTone)),
                    ),
                    if (e.propertyName != null) Text(e.propertyName!, style: CustomTypography.bodySmall),
                  ],
                ),
              ),
              _ScoreBox(score: e.score, max: e.maxScore, percent: e.percent, tone: e.resultTone),
            ],
          ),
        ),
        if (def != null)
          for (final section in def.sections) ...[
            const SizedBox(height: 16),
            SectionHeader(title: section.title),
            const SizedBox(height: 8),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, item) in section.items.indexed) ...[
                    if (i > 0) Divider(height: 20, color: CustomColors.border),
                    _AnswerView(item: item, answer: answers[item.id], definition: def),
                  ],
                ],
              ),
            ),
          ],
        const SizedBox(height: 16),
        if (e.pendingAck)
          AppCard(
            child: LabeledField(
              label: 'Tu comentario (opcional)',
              field: AppTextField(controller: _note, hintText: 'Si quieres dejar tu opinión', maxLines: 3),
            ),
          )
        else if (e.acknowledgedAt != null)
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(CustomIcons.verified, color: CustomColors.success, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Acuse el ${dayMonth(e.acknowledgedAt!)}', style: CustomTypography.label.copyWith(color: CustomColors.textPrimary)),
                      if (e.acknowledgementNote != null) ...[
                        const SizedBox(height: 4),
                        Text(e.acknowledgementNote!, style: CustomTypography.bodySmall),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _AnswerView extends StatelessWidget {
  const _AnswerView({required this.item, required this.answer, required this.definition});

  final EvalItem item;
  final EvalAnswer? answer;
  final EvalDefinition definition;

  @override
  Widget build(BuildContext context) {
    final a = answer;
    String value;
    switch (item.type) {
      case 'rating':
        final level = definition.scale.indexWhere((s) => s.points == a?.value);
        final label = level < 0 ? '' : (definition.scale[level].label.isNotEmpty ? definition.scale[level].label : '');
        value = a?.value == null ? 'Sin calificar' : '${a!.value} de ${definition.topPoints}${label.isEmpty ? '' : ' · $label'}';
      case 'choice':
        value = a?.value == null || a!.value! >= item.options.length ? '—' : item.options[a.value!];
      case 'number':
        value = a?.value?.toString() ?? '—';
      default:
        value = a?.text ?? '—';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.label, style: CustomTypography.body.copyWith(color: CustomColors.textPrimary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(value, style: CustomTypography.body.copyWith(color: CustomColors.textBody)),
        if (a?.note != null) ...[
          const SizedBox(height: 4),
          Text(a!.note!, style: CustomTypography.bodySmall),
        ],
      ],
    );
  }
}

/// Llenar una evaluación desde el teléfono: persona, formato y respuestas,
/// con el puntaje calculado mientras se califica.
class NewEvaluationPage extends ConsumerStatefulWidget {
  const NewEvaluationPage({super.key});

  @override
  ConsumerState<NewEvaluationPage> createState() => _NewEvaluationPageState();
}

class _NewEvaluationPageState extends ConsumerState<NewEvaluationPage> {
  EvalPerson? _person;
  EvalTemplate? _template;
  DateTime _on = DateTime.now();
  final _answers = <String, EvalAnswer>{};
  final _texts = <String, TextEditingController>{};
  var _busy = false;

  @override
  void dispose() {
    for (final c in _texts.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _text(String id) => _texts.putIfAbsent(id, TextEditingController.new);

  void _set(EvalItem item, {int? value}) => setState(() {
    final prev = _answers[item.id] ?? EvalAnswer(itemId: item.id);
    _answers[item.id] = EvalAnswer(itemId: item.id, value: value, text: prev.text, note: prev.note);
  });

  Future<void> _save() async {
    final def = _template!.definition;
    final missing = def.items.where((i) => i.required && i.type != 'text' && _answers[i.id]?.value == null).toList();
    if (missing.isNotEmpty) {
      showToast(context, 'Falta calificar: ${missing.first.label}');
      return;
    }
    final answers = [
      for (final item in def.items)
        EvalAnswer(
          itemId: item.id,
          value: _answers[item.id]?.value,
          text: item.type == 'text' ? _texts[item.id]?.text : null,
          note: item.type != 'text' ? _texts['note:${item.id}']?.text : null,
        ),
    ].where((a) => a.value != null || (a.text?.trim().isNotEmpty ?? false) || (a.note?.trim().isNotEmpty ?? false)).toList();
    setState(() => _busy = true);
    try {
      final e = await ref
          .read(staffRepositoryProvider)
          .createEvaluation(templateId: _template!.id, employeeId: _person!.employeeId, evaluatedOn: _iso(_on), answers: answers);
      ref
        ..invalidate(teamEvaluationsProvider)
        ..invalidate(evaluationPeopleProvider);
      if (!mounted) return;
      showToast(context, 'Evaluación guardada: ${e.score}/${e.maxScore}${e.resultLabel == null ? '' : ' · ${e.resultLabel}'}.');
      context.pushReplacement('/evaluations/${e.id}');
    } catch (err) {
      if (mounted) showToast(context, errorMessage(err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_person == null) return _pickPerson();
    if (_template == null) return _pickTemplate();
    final def = _template!.definition;
    final r = def.result(_answers);
    return HrPage(
      title: _template!.name,
      overline: _person!.fullName,
      trailing: _ScoreBox(score: r.score, max: r.max, percent: r.percent, label: r.band?.label, tone: r.band?.tone),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (def.instructions.isNotEmpty) ...[
            DetailBanner(icon: CustomIcons.info, message: def.instructions),
            const SizedBox(height: 12),
          ],
          AppCard(
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _on,
                firstDate: DateTime.now().subtract(const Duration(days: 90)),
                lastDate: DateTime.now(),
                locale: const Locale('es'),
              );
              if (d != null) setState(() => _on = d);
            },
            child: Row(
              children: [
                Icon(CustomIcons.calendar, size: 18, color: CustomColors.textSecondary),
                const SizedBox(width: 10),
                Expanded(child: Text('Fecha: ${dayMonth(_on)} ${_on.year}', style: CustomTypography.body.copyWith(color: CustomColors.textPrimary))),
                Text(def.shareWithEmployee ? 'La verá la persona' : 'Interna', style: CustomTypography.bodySmall),
              ],
            ),
          ),
          for (final section in def.sections) ...[
            const SizedBox(height: 18),
            SectionHeader(title: section.title),
            const SizedBox(height: 8),
            for (final item in section.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(child: _ItemInput(state: this, item: item, definition: def)),
              ),
          ],
          const SizedBox(height: 12),
          PrimaryButton(label: 'Guardar evaluación', isLoading: _busy, onPressed: _busy ? null : _save),
        ],
      ),
    );
  }

  Widget _pickPerson() {
    final async = ref.watch(evaluationPeopleProvider);
    final people = async.valueOrNull;
    return HrPage(
      title: '¿A quién evalúas?',
      body: people == null
          ? (async.hasError ? hrError(async.error, () => ref.refresh(evaluationPeopleProvider.future)) : hrLoading(cards: 4, first: 60))
          : people.isEmpty
          ? const Center(child: EmptyState(icon: CustomIcons.team, title: 'No hay a quién evaluar en tu área'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final p in people)
                        AppListTile(
                          icon: CustomIcons.person,
                          title: p.fullName,
                          subtitle: [
                            if (p.position.isNotEmpty) p.position,
                            p.lastEvaluated == null ? 'Sin evaluaciones' : 'Última: ${_date(p.lastEvaluated!)}',
                          ].join(' · '),
                          onTap: () => setState(() => _person = p),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _pickTemplate() {
    final async = ref.watch(evaluationTemplatesProvider);
    final templates = async.valueOrNull;
    return HrPage(
      title: 'Formato',
      overline: _person!.fullName,
      trailing: TertiaryButton(label: 'Cambiar', onPressed: () => setState(() => _person = null)),
      body: templates == null
          ? (async.hasError ? hrError(async.error, () => ref.refresh(evaluationTemplatesProvider.future)) : hrLoading(cards: 4, first: 60))
          : templates.isEmpty
          ? const Center(
              child: EmptyState(
                icon: CustomIcons.document,
                title: 'Aún no hay formatos',
                message: 'Un administrador los agrega en la web, en RRHH → Evaluaciones.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                for (final t in templates)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () => setState(() => _template = t),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.name, style: CustomTypography.cardTitle.copyWith(fontSize: 16)),
                          const SizedBox(height: 4),
                          Text(
                            t.description ??
                                '${t.definition.items.length} puntos · escala del ${t.definition.scale.isEmpty ? 0 : t.definition.scale.last.points} al ${t.definition.topPoints}',
                            style: CustomTypography.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _ItemInput extends StatelessWidget {
  const _ItemInput({required this.state, required this.item, required this.definition});

  final _NewEvaluationPageState state;
  final EvalItem item;
  final EvalDefinition definition;

  @override
  Widget build(BuildContext context) {
    final value = state._answers[item.id]?.value;
    Widget input;
    switch (item.type) {
      case 'rating':
        final idx = definition.scale.indexWhere((s) => s.points == value);
        final rubric = idx >= 0 && idx < item.rubric.length && item.rubric[idx].isNotEmpty ? item.rubric[idx] : null;
        input = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in definition.scale.reversed)
                  ChoiceChip(
                    label: Text(s.label.isEmpty ? '${s.points}' : '${s.points} · ${s.label}'),
                    selected: value == s.points,
                    onSelected: (on) => state._set(item, value: on ? s.points : null),
                  ),
              ],
            ),
            if (rubric != null) ...[
              const SizedBox(height: 6),
              Text(rubric, style: CustomTypography.bodySmall),
            ],
          ],
        );
      case 'choice':
        input = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, o) in item.options.indexed)
              ChoiceChip(label: Text(o), selected: value == i, onSelected: (on) => state._set(item, value: on ? i : null)),
          ],
        );
      case 'number':
        input = NumberStepper(
          value: value ?? item.min ?? 0,
          min: item.min ?? 0,
          max: item.max ?? 100,
          onChanged: (v) => state._set(item, value: v),
        );
      default:
        input = AppTextField(controller: state._text(item.id), hintText: 'Escribe aquí', maxLines: 3);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.required ? item.label : '${item.label} (opcional)',
          style: CustomTypography.body.copyWith(color: CustomColors.textPrimary, fontWeight: FontWeight.w600),
        ),
        if (item.help.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(item.help, style: CustomTypography.bodySmall),
        ],
        const SizedBox(height: 10),
        input,
        if (item.allowNote && item.type != 'text') ...[
          const SizedBox(height: 10),
          AppTextField(controller: state._text('note:${item.id}'), hintText: 'Observación (opcional)', maxLines: 2),
        ],
      ],
    );
  }
}
