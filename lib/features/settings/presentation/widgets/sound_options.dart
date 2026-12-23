import 'dart:async';

import 'package:argos_app/core/sound/notice_sound.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lista de sonidos: tocar uno lo elige y lo hace sonar.
class SoundOptions extends ConsumerWidget {
  const SoundOptions({super.key, required this.selected, required this.onChanged, this.companySound});

  /// null = "el de la empresa" (solo con [companySound]).
  final NoticeSound? selected;

  /// null = no se puede cambiar ahora.
  final ValueChanged<NoticeSound?>? onChanged;

  /// Si viene, la primera opción es usar el de la empresa.
  final NoticeSound? companySound;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void pick(NoticeSound? sound) {
      unawaited(ref.read(noticeSoundPlayerProvider).play(sound ?? companySound ?? NoticeSound.argos));
      onChanged?.call(sound);
    }

    final company = companySound;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          if (company != null)
            _option(
              title: 'El de la empresa',
              subtitle: company.label,
              icon: CustomIcons.company,
              on: selected == null,
              onTap: () => pick(null),
            ),
          for (final sound in NoticeSound.values)
            _option(
              title: sound.label,
              subtitle: sound.detail,
              icon: sound.icon,
              on: selected == sound,
              onTap: () => pick(sound),
            ),
        ],
      ),
    );
  }

  Widget _option({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool on,
    required VoidCallback onTap,
  }) => Semantics(
    selected: on,
    inMutuallyExclusiveGroup: true,
    child: AppListTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: onChanged == null ? null : onTap,
      trailing: Icon(
        on ? CustomIcons.check : CustomIcons.play,
        size: 24,
        color: on ? CustomColors.action : CustomColors.textMuted,
      ),
    ),
  );
}
