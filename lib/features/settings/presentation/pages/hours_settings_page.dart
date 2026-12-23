import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/models/company_config.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:argos_app/features/settings/presentation/widgets/settings_load.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Horas de entrada y salida del huésped, alarma de check-out, tolerancia de
/// las llegadas tarde, tiempo de desayuno y almuerzo e instrucciones para el huésped.
class HoursSettingsPage extends ConsumerStatefulWidget {
  const HoursSettingsPage({super.key});

  @override
  ConsumerState<HoursSettingsPage> createState() => _HoursSettingsPageState();
}

class _HoursSettingsPageState extends ConsumerState<HoursSettingsPage> {
  /// Lo cambiado y sin guardar.
  final _changes = <String, Object?>{};
  final _instructions = TextEditingController();
  var _filled = false;
  var _saving = false;

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _pickTime(String key, String current) async {
    final parts = current.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.tryParse(parts.first) ?? 0, minute: int.tryParse(parts.last) ?? 0),
      cancelText: 'Cancelar',
      confirmText: 'Listo',
      helpText: 'Elige la hora',
    );
    if (picked == null || !mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    setState(() => _changes[key] = '${two(picked.hour)}:${two(picked.minute)}');
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).save(_changes);
      final _ = await ref.refresh(companyConfigProvider.future);
      if (!mounted) return;
      setState(_changes.clear);
      showToast(context, 'Cambios guardados.');
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormScaffold(
      title: 'Horarios y reglas',
      subtitle: 'Se usan en las reservas, los avisos, la asistencia y en lo que ve el huésped.',
      onBack: () => context.pop(),
      footer: PrimaryButton(
        label: 'Guardar',
        isLoading: _saving,
        onPressed: _changes.isEmpty || _saving ? null : _save,
      ),
      children: [
        SettingsLoad(
          value: ref.watch(companyConfigProvider),
          onRetry: () => ref.invalidate(companyConfigProvider),
          data: _form,
        ),
      ],
    );
  }

  /// Una fila de minutos; si el valor guardado no está en la lista, se suma.
  List<Widget> _minutes(String title, String key, int value, List<int> options, {required String zero}) => [
    Text(title.toUpperCase(), style: CustomTypography.label),
    const SizedBox(height: 4),
    FilterChips<int>(
      padding: EdgeInsets.zero,
      options: [
        for (final m in {...options, value}.toList()..sort())
          FilterOption(value: m, label: m == 0 ? zero : '$m min'),
      ],
      selected: {value},
      onChanged: (v) {
        if (v.isNotEmpty) setState(() => _changes[key] = v.first);
      },
    ),
    const SizedBox(height: 24),
  ];

  Widget _form(CompanyConfig config) {
    if (!_filled) {
      _filled = true;
      _instructions.text = config.guestInstructions;
    }
    final checkin = '${_changes['checkin_time'] ?? config.checkinTime}';
    final checkout = '${_changes['checkout_time'] ?? config.checkoutTime}';
    final alarm = _changes['checkout_alarm_minutes'] as int? ?? config.checkoutAlarmMinutes;

    Widget time(String title, String key, String value) => AppListTile(
      icon: CustomIcons.time,
      title: title,
      onTap: () => _pickTime(key, value),
      trailing: Text(value, style: CustomTypography.cardTitle),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              time('Entrada del huésped', 'checkin_time', checkin),
              Divider(height: 1, color: CustomColors.divider),
              time('Salida del huésped', 'checkout_time', checkout),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ..._minutes(
          'Avisar antes de la salida',
          'checkout_alarm_minutes',
          alarm,
          const [0, 15, 30, 60, 90, 120],
          zero: 'A la hora',
        ),
        ..._minutes(
          'Tolerancia para llegar a trabajar',
          'late_grace_minutes',
          _changes['late_grace_minutes'] as int? ?? config.lateGraceMinutes,
          const [0, 5, 10, 15, 30],
          zero: 'Ninguna',
        ),
        ..._minutes(
          'Tiempo de desayuno',
          'breakfast_minutes',
          _changes['breakfast_minutes'] as int? ?? config.breakfastMinutes,
          const [0, 15, 30, 45, 60],
          zero: 'No se marca',
        ),
        ..._minutes(
          'Tiempo de almuerzo',
          'lunch_minutes',
          _changes['lunch_minutes'] as int? ?? config.lunchMinutes,
          const [0, 30, 45, 60, 90],
          zero: 'No se marca',
        ),
        LabeledField(
          label: 'Instrucciones para el huésped',
          field: AppTextField(
            controller: _instructions,
            maxLines: 8,
            hintText: 'Dónde recoger las llaves, el wifi, las reglas de la casa…',
            onChanged: (v) => setState(() => _changes['guest_instructions'] = v),
          ),
        ),
      ],
    );
  }
}
