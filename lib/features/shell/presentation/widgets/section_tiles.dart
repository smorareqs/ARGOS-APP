import 'package:argos_app/features/auth/models/session.dart';
import 'package:argos_app/features/shell/models/shell_tab.dart';
import 'package:argos_app/features/shell/presentation/pages/home_shell_page.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Accesos a los destinos que la persona puede abrir y no caben en su barra.
/// [skip]: los que la pantalla ya ofrece con su propio acceso.
List<Widget> sectionTiles(BuildContext context, Session session, {Set<ShellTab> skip = const {}}) => [
  for (final tab in sectionsForSession(session))
    if (!skip.contains(tab))
      AppListTile(
        icon: shellTabIcon(tab),
        title: _title(tab),
        subtitle: _detail(tab),
        onTap: () => context.push('/section/${tab.id}'),
      ),
];

String _title(ShellTab tab) => switch (tab) {
  ShellTab.security => 'Tablero de seguridad',
  ShellTab.alarms => 'Alarmas de salida',
  ShellTab.sharedAreas => 'Áreas comunes',
  ShellTab.tickets => 'Incidencias',
  _ => tab.label,
};

String _detail(ShellTab tab) => switch (tab) {
  ShellTab.today => 'Las tareas del día',
  ShellTab.team => 'Quién hace qué hoy',
  ShellTab.security => 'Llegadas, salidas y hospedados de hoy',
  ShellTab.alarms => 'Huéspedes que ya deberían haber salido',
  ShellTab.sharedAreas => 'Reservas de huéspedes por día',
  ShellTab.reservations => 'Llegadas, salidas y hospedados',
  ShellTab.inventory => 'Mi custodia, blancos y control de sucios',
  ShellTab.tickets => 'Reportadas en tus propiedades',
  _ => 'Espacios, placas y asignaciones',
};
