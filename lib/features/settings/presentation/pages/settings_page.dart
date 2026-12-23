import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:argos_app/features/settings/presentation/widgets/configurable_by.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Una parte configurable de la app: qué es, dónde se cambia y con qué
/// permiso. Para agregar otra basta una fila en [settingSections].
class SettingSection {
  const SettingSection({
    required this.permission,
    required this.route,
    required this.icon,
    required this.title,
    required this.detail,
  });

  final String permission;
  final String route;
  final IconData icon;
  final String title;
  final String detail;
}

const settingSections = [
  SettingSection(
    permission: 'users.manage',
    route: '/settings/people',
    icon: CustomIcons.team,
    title: 'Colaboradores',
    detail: 'Invitar, cambiar de rol y suspender',
  ),
  SettingSection(
    permission: 'roles.manage',
    route: '/settings/roles',
    icon: CustomIcons.verified,
    title: 'Roles y permisos',
    detail: 'Qué puede ver y hacer cada rol',
  ),
  SettingSection(
    permission: 'settings.appearance',
    route: '/settings/appearance',
    icon: CustomIcons.photo,
    title: 'Colores de la app',
    detail: 'Los de tu marca, para todo el equipo',
  ),
  SettingSection(
    permission: 'settings.notifications',
    route: '/settings/sound',
    icon: CustomIcons.notifications,
    title: 'Sonido de los avisos',
    detail: 'Cómo suena la app cuando llega algo',
  ),
  SettingSection(
    permission: 'tenant.settings',
    route: '/settings/hours',
    icon: CustomIcons.time,
    title: 'Horarios y reglas',
    detail: 'Llegadas tarde, desayuno, almuerzo y huéspedes',
  ),
  SettingSection(
    permission: 'tasks.templates',
    route: '/task-templates',
    icon: CustomIcons.cleaning,
    title: 'Tareas y plantillas',
    detail: 'Pasos, equipo y fotos de cada tarea',
  ),
];

/// Configuración de la empresa (fase08.md): cada parte dice qué roles la
/// pueden cambiar.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myPermissionsProvider);
    final sections = settingSections.where((s) => mine.contains(s.permission));
    return FormScaffold(
      title: 'Configuración',
      subtitle: 'Lo que cambies aquí vale para toda la empresa.',
      onBack: () => context.pop(),
      children: [
        if (sections.isEmpty)
          const EmptyState(
            icon: CustomIcons.lock,
            title: 'Sin acceso',
            message: 'Tu rol ya no puede cambiar la configuración.',
          ),
        for (final s in sections)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppListTile(
                    icon: s.icon,
                    title: s.title,
                    subtitle: s.detail,
                    onTap: () => context.push(s.route),
                  ),
                  Divider(height: 1, color: CustomColors.divider),
                  ConfigurableBy(permission: s.permission, title: s.title),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
