import 'package:argos_app/features/inventory/presentation/pages/inventory_page.dart';
import 'package:argos_app/features/itinerary/presentation/pages/itinerary_page.dart';
import 'package:argos_app/features/parking/presentation/pages/parking_page.dart';
import 'package:argos_app/features/reservations/presentation/pages/reservations_page.dart';
import 'package:argos_app/features/security/presentation/pages/security_pages.dart';
import 'package:argos_app/features/shell/models/shell_tab.dart';
import 'package:argos_app/features/tasks/presentation/pages/team_page.dart';
import 'package:argos_app/features/tickets/presentation/pages/tickets_page.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Un destino que no cabe en la barra inferior, abierto desde Más o Perfil.
class SectionPage extends StatelessWidget {
  const SectionPage({super.key, required this.tab});

  final ShellTab tab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CustomColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 8, top: 4),
                child: AppIconButton(
                  icon: CustomIcons.arrowBack,
                  semanticLabel: 'Volver',
                  onPressed: () => context.pop(),
                ),
              ),
            ),
            Expanded(
              child: switch (tab) {
                ShellTab.today => ItineraryPage(onOpenProfile: () => context.push('/profile')),
                ShellTab.team => const TeamPage(),
                ShellTab.security => const SecurityBoardPage(),
                ShellTab.alarms => const SecurityAlarmsPage(),
                ShellTab.sharedAreas => const SecurityAreasPage(),
                ShellTab.reservations => const ReservationsPage(),
                ShellTab.inventory => const InventoryPage(),
                ShellTab.tickets => const TicketsPage(),
                _ => const ParkingPage(),
              },
            ),
          ],
        ),
      ),
    );
  }
}
