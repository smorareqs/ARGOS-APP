import 'package:argos_app/features/hr/data/hr_repository.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Acceso en Más a las llegadas tarde justificadas, con las que faltan.
class JustificationsTile extends ConsumerWidget {
  const JustificationsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(justificationsProvider).valueOrNull?.pending ?? 0;
    return AppListTile(
      icon: CustomIcons.alarm,
      title: 'Llegadas tarde',
      subtitle: switch (pending) {
        0 => 'Justificaciones del equipo',
        1 => '1 justificación por revisar',
        _ => '$pending justificaciones por revisar',
      },
      onTap: () => context.push('/attendance/justifications'),
    );
  }
}
