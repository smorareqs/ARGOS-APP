import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:argos_app/features/settings/presentation/widgets/settings_load.dart';
import 'package:argos_app/features/settings/presentation/widgets/sound_options.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Sonido de los avisos de la empresa. Se guarda al tocarlo.
class SoundSettingsPage extends ConsumerStatefulWidget {
  const SoundSettingsPage({super.key});

  @override
  ConsumerState<SoundSettingsPage> createState() => _SoundSettingsPageState();
}

class _SoundSettingsPageState extends ConsumerState<SoundSettingsPage> {
  var _saving = false;

  Future<void> _save(Map<String, Object?> changes) async {
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).save(changes);
      final _ = await ref.refresh(companyConfigProvider.future);
      if (mounted) await refreshAfterSettings(ref);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormScaffold(
      title: 'Sonido de los avisos',
      subtitle: 'Toca un sonido para escucharlo y elegirlo. Si el teléfono está en silencio, no suena.',
      onBack: () => context.pop(),
      children: [
        SettingsLoad(
          value: ref.watch(companyConfigProvider),
          onRetry: () => ref.invalidate(companyConfigProvider),
          data: (config) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SoundOptions(
                selected: config.sound,
                onChanged: _saving ? null : (s) => _save({'notification_sound': s!.name}),
              ),
              const SizedBox(height: 20),
              AppCard(
                padding: EdgeInsets.zero,
                child: AppListTile(
                  title: 'Cada persona puede elegir el suyo',
                  subtitle: config.personalSound
                      ? 'Lo cambian en su perfil, en Notificaciones'
                      : 'Ahora todos usan el de la empresa',
                  trailing: AppToggle(
                    value: config.personalSound,
                    semanticLabel: 'Cada persona puede elegir el suyo',
                    onChanged: _saving ? null : (v) => _save({'notification_sound_personal': v}),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
