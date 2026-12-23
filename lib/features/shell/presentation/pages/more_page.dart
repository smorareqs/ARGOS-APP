import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/chat/presentation/widgets/chat_entry_tile.dart';
import 'package:argos_app/features/hr/presentation/widgets/justifications_tile.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:argos_app/features/settings/presentation/widgets/company_mark.dart';
import 'package:argos_app/features/shell/models/shell_tab.dart';
import 'package:argos_app/features/shell/presentation/widgets/section_tiles.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// C11 · Más (supervisor y admin): perfil y accesos a las secciones que no
/// caben en la barra inferior.
class MorePage extends ConsumerWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionControllerProvider);
    if (state is! AuthSignedIn) return const SizedBox.shrink();
    final session = state.session;
    final tabs = tabsForSession(session);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('Más', style: CustomTypography.pageTitle),
          ),
          const SizedBox(height: CustomDimensions.spacingLg),
          AppCard(
            padding: EdgeInsets.zero,
            child: AppListTile(
              leading: Avatar(name: session.user.fullName),
              title: session.user.fullName,
              subtitle: 'Perfil · ${session.roleName}',
              onTap: () => context.push('/profile'),
            ),
          ),
          const SizedBox(height: CustomDimensions.spacingLg),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                const ChatEntryTile(),
                ...sectionTiles(context, session, skip: const {ShellTab.inventory, ShellTab.tickets}),
                if (session.can('tasks.manage') || session.can('tasks.templates'))
                  AppListTile(
                    icon: CustomIcons.activities,
                    title: 'Plantillas de tareas',
                    subtitle: 'Las tareas de siempre, ya armadas',
                    onTap: () => context.push('/task-templates'),
                  ),
                if (session.can('properties.manage'))
                  AppListTile(
                    icon: CustomIcons.camera,
                    title: 'Checklists de limpieza',
                    subtitle: 'Qué se revisa y qué puntos piden foto',
                    onTap: () => context.push('/checklists'),
                  ),
                if (session.can('inventory.read') && !tabs.contains(ShellTab.inventory))
                  AppListTile(
                    icon: CustomIcons.equipment,
                    title: 'Inventario',
                    subtitle: 'Mi custodia, blancos y control de sucios',
                    onTap: () => context.push('/inventory'),
                  ),
                if (session.can('maintenance.read') && !tabs.contains(ShellTab.tickets))
                  AppListTile(
                    icon: CustomIcons.tickets,
                    title: 'Incidencias',
                    subtitle: 'Reportadas en tus propiedades',
                    onTap: () => context.push('/tickets'),
                  ),
                if (session.permissions.contains('metrics.team') || session.permissions.contains('metrics.all'))
                  AppListTile(
                    icon: CustomIcons.metrics,
                    title: 'Métricas del equipo',
                    subtitle: 'Ranking por rol, semana o mes',
                    onTap: () => context.push('/metrics/team'),
                  ),
                if (session.permissions.contains('metrics.all'))
                  AppListTile(
                    icon: CustomIcons.reports,
                    title: 'Reportes del mes',
                    subtitle: 'Ocupación, limpiezas e incidencias por propiedad',
                    onTap: () => context.push('/reports'),
                  ),
                if (session.permissions.contains('hr.attendance.review')) const JustificationsTile(),
                if (session.can('hr.attendance.manage') || session.can('tasks.assign'))
                  AppListTile(
                    icon: CustomIcons.team,
                    title: 'Asistencia del equipo',
                    subtitle: 'Entradas, desayuno, almuerzo y salidas',
                    onTap: () => context.push('/attendance/team'),
                  ),
                if (session.can('users.manage') || session.can('hr.schedules.manage'))
                  AppListTile(
                    icon: CustomIcons.week,
                    title: 'Horarios del personal',
                    subtitle: 'Días y horas de cada persona',
                    onTap: () => context.push('/schedules'),
                  ),
                if (session.permissions.contains('tasks.execute') || session.permissions.contains('tasks.assign'))
                  AppListTile(
                    icon: CustomIcons.checkOut,
                    title: 'Cola de hoy',
                    subtitle: 'Limpiezas en el orden en que salen los huéspedes',
                    onTap: () => context.push('/tasks/queue'),
                  ),
                if (session.permissions.contains('hr.requests.own'))
                  AppListTile(
                    icon: CustomIcons.calendar,
                    title: 'Mis turnos',
                    subtitle: 'Tu horario de las próximas semanas',
                    onTap: () => context.push('/roster'),
                  ),
                if (session.permissions.contains('hr.requests.own') || session.permissions.contains('hr.requests.team'))
                  AppListTile(
                    icon: CustomIcons.document,
                    title: 'Solicitudes',
                    subtitle: 'Vacaciones, permisos y cambios de turno',
                    onTap: () => context.push('/hr/requests'),
                  ),
                if (session.permissions.contains('hr.evaluations.own') || session.permissions.contains('hr.evaluations.team') || session.permissions.contains('hr.evaluations.manage'))
                  AppListTile(
                    icon: CustomIcons.verified,
                    title: 'Evaluaciones',
                    subtitle: 'Evaluar a tu equipo y ver resultados',
                    onTap: () => context.push('/evaluations'),
                  ),
                if (session.permissions.contains('hr.attendance.own'))
                  AppListTile(
                    icon: CustomIcons.time,
                    title: 'Mi asistencia',
                    subtitle: 'Marcar entrada y salida',
                    onTap: () => context.push('/attendance'),
                  ),
                AppListTile(
                  icon: CustomIcons.notifications,
                  title: 'Notificaciones',
                  subtitle: 'Qué te llega al teléfono y al correo',
                  onTap: () => context.push('/profile/notifications'),
                ),
                if (canOpenSettings(session))
                  AppListTile(
                    icon: CustomIcons.filter,
                    title: 'Configuración',
                    subtitle: 'Ajustes de la app para todo el equipo',
                    onTap: () => context.push('/settings'),
                  ),
                AppListTile(
                  icon: CustomIcons.sync,
                  title: 'Sincronización',
                  subtitle: 'Fotos y cambios pendientes de enviar',
                  onTap: () => context.push('/sync'),
                ),
              ],
            ),
          ),
          if (CompanyMark.isBranded(session.tenant)) ...[
            const SizedBox(height: CustomDimensions.spacingLg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: CompanyMark(tenant: session.tenant),
            ),
          ],
        ],
      ),
    );
  }
}
