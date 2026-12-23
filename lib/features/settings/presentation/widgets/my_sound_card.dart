import 'package:argos_app/core/sound/notice_sound.dart';
import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:argos_app/features/settings/presentation/widgets/sound_options.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Perfil › Notificaciones: el sonido propio, solo si la empresa deja que
/// cada persona elija.
class MySoundCard extends ConsumerWidget {
  const MySoundCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sound = ref.watch(mySoundProvider).valueOrNull;
    if (sound == null || !sound.allowed) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: AppListTile(
          icon: sound.active.icon,
          title: 'Sonido',
          subtitle: sound.personal == null ? '${sound.active.label} · el de la empresa' : sound.active.label,
          onTap: () => showArgosSheet<void>(context, builder: (_) => const _MySoundSheet()),
        ),
      ),
    );
  }
}

class _MySoundSheet extends ConsumerStatefulWidget {
  const _MySoundSheet();

  @override
  ConsumerState<_MySoundSheet> createState() => _MySoundSheetState();
}

class _MySoundSheetState extends ConsumerState<_MySoundSheet> {
  var _saving = false;

  Future<void> _save(NoticeSound? sound) async {
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).setMySound(sound?.name);
      final _ = await ref.refresh(mySoundProvider.future);
      if (mounted) await refreshAfterSettings(ref);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sound = ref.watch(mySoundProvider).valueOrNull;
    return SheetScaffold(
      title: 'Sonido de tus avisos',
      child: sound == null
          ? const SizedBox(height: 120)
          : SingleChildScrollView(
              child: SoundOptions(
                selected: sound.personal,
                companySound: sound.company,
                onChanged: _saving ? null : _save,
              ),
            ),
    );
  }
}
