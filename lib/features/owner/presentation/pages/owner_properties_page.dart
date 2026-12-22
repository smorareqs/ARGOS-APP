import 'package:argos_app/features/hospitality/models/hospitality.dart';
import 'package:argos_app/features/hospitality/models/reservation.dart';
import 'package:argos_app/features/hr/data/hr_repository.dart';
import 'package:argos_app/features/hr/models/hr.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:argos_app/features/owner/data/owner_repository.dart';
import 'package:argos_app/features/owner/models/owned_property.dart';
import 'package:argos_app/features/reservations/presentation/pages/reservations_page.dart';
import 'package:argos_app/features/tickets/models/ticket.dart';
import 'package:argos_app/features/tickets/presentation/widgets/ticket_card.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

bool _openTicket(Ticket t) =>
    t.status != TicketStatus.resolved && t.status != TicketStatus.closed && t.status != TicketStatus.rejected;

bool _liveReservation(Reservation r) =>
    r.status != ReservationStatus.cancelled &&
    r.status != ReservationStatus.noShow &&
    r.status != ReservationStatus.checkedOut;

/// Propietario · Mis propiedades: resumen del mes y una tarjeta por propiedad
/// con quién está hospedado o la próxima llegada e incidencias abiertas.
class OwnerPropertiesPage extends ConsumerWidget {
  const OwnerPropertiesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ownedPropertiesProvider);
    final report = ref.watch(monthReportProvider(monthKey(DateTime.now()))).valueOrNull;
    final reservations = ref.watch(ownerReservationsProvider).valueOrNull ?? const <Reservation>[];
    final tickets = ref.watch(ownerTicketsProvider).valueOrNull ?? const <Ticket>[];

    Future<void> refresh() async {
      ref
        ..invalidate(ownerReservationsProvider)
        ..invalidate(ownerTicketsProvider)
        ..invalidate(monthReportProvider(monthKey(DateTime.now())));
      await ref.refresh(ownedPropertiesProvider.future).then((_) {}, onError: (_) {});
    }

    final list = async.valueOrNull;
    Widget body;
    if (list == null && async.isLoading) {
      body = hrLoading(first: 120);
    } else if (list == null) {
      body = hrError(async.error, refresh);
    } else {
      final today = DateTime.now();
      final inHouse = reservations
          .where((r) => r.status == ReservationStatus.checkedIn && list.any((p) => p.id == r.propertyId))
          .length;
      final open = tickets.where((t) => _openTicket(t) && list.any((p) => p.id == t.propertyId)).length;
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          MetricGrid(
            tiles: [
              MetricTile(icon: CustomIcons.properties, label: 'Propiedades', value: '${list.length}'),
              MetricTile(
                icon: CustomIcons.reservations,
                label: 'Ocupación del mes',
                value: '${report?.occupancy ?? '–'}',
                suffix: report == null ? null : '%',
              ),
              MetricTile(icon: CustomIcons.guest, label: 'Hospedadas hoy', value: '$inHouse'),
              MetricTile(
                icon: CustomIcons.incident,
                label: 'Incidencias abiertas',
                value: '$open',
                lowerIsBetter: true,
              ),
            ],
          ),
          const SizedBox(height: 22),
          SectionHeader(title: 'Mis propiedades · ${list.length}'),
          const SizedBox(height: 8),
          if (list.isEmpty)
            const EmptyState(
              icon: CustomIcons.properties,
              title: 'Sin propiedades',
              message: 'Cuando la empresa te asigne una propiedad, aparece aquí.',
            )
          else
            for (final p in list) ...[
              _PropertyCard(
                property: p,
                stay: _currentOrNext(reservations, p, today),
                openTickets: tickets.where((t) => t.propertyId == p.id && _openTicket(t)).length,
                occupancy: report?.properties.where((r) => r.code == p.code).firstOrNull?.occupancy,
                onTap: () => context.push('/owner/properties/${p.id}'),
              ),
              const SizedBox(height: 10),
            ],
        ],
      );
    }

    return HrPage(title: 'Mis propiedades', overline: 'Propietario', showBack: false, onRefresh: refresh, body: body);
  }
}

Reservation? _currentOrNext(List<Reservation> all, OwnedProperty p, DateTime today) {
  final mine = all.where((r) => r.propertyId == p.id && _liveReservation(r)).toList()
    ..sort((a, b) => a.checkInDate.compareTo(b.checkInDate));
  return mine.where((r) => r.status == ReservationStatus.checkedIn).firstOrNull ?? mine.firstOrNull;
}

String _stayLine(Reservation r) {
  if (r.status == ReservationStatus.checkedIn) {
    return 'Hospedado · sale ${shortDay(r.checkOutDate)}';
  }
  return 'Próxima llegada · ${shortDay(r.checkInDate)} · ${r.nights} ${r.nights == 1 ? 'noche' : 'noches'}';
}

class _PropertyCard extends StatelessWidget {
  const _PropertyCard({
    required this.property,
    required this.stay,
    required this.openTickets,
    required this.occupancy,
    required this.onTap,
  });

  final OwnedProperty property;
  final Reservation? stay;
  final int openTickets;
  final int? occupancy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = property;
    final s = stay;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ObjectTile(icon: p.typeIcon, tint: p.tint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${p.code} · ${p.typeLabel.toUpperCase()}',
                  style: CustomTypography.label.copyWith(color: CustomColors.textMuted, letterSpacing: 1),
                ),
                const SizedBox(height: 2),
                Text(p.name, style: CustomTypography.cardTitle),
                if (p.place.isNotEmpty) Text(p.place, style: CustomTypography.bodySmall),
                const SizedBox(height: 8),
                Text(
                  s == null ? 'Sin reservas próximas' : _stayLine(s),
                  style: CustomTypography.body.copyWith(
                    fontSize: 14,
                    color: s?.status == ReservationStatus.checkedIn ? CustomColors.primary : CustomColors.textSecondary,
                    fontWeight: s?.status == ReservationStatus.checkedIn ? FontWeight.w600 : null,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (occupancy != null) TintLabel(label: 'Ocupación $occupancy%', tint: CustomTints.sky),
                    if (openTickets > 0)
                      TintLabel(
                        label: '$openTickets ${openTickets == 1 ? 'incidencia' : 'incidencias'}',
                        tint: CustomTints.rust,
                      )
                    else
                      TintLabel(label: 'Sin incidencias', tint: CustomTints.sage),
                    if (!p.isActive) TintLabel(label: 'Inactiva', tint: CustomTints.stone),
                  ],
                ),
              ],
            ),
          ),
          const Icon(CustomIcons.chevronRight, color: CustomColors.textMuted),
        ],
      ),
    );
  }
}

/// Propietario · Ficha de una propiedad: datos, el mes, reservas e
/// incidencias.
class OwnerPropertyPage extends ConsumerWidget {
  const OwnerPropertyPage({super.key, required this.propertyId});

  final String propertyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(ownedPropertiesProvider);
    final p = list.valueOrNull?.where((x) => x.id == propertyId).firstOrNull;
    final report = ref.watch(monthReportProvider(monthKey(DateTime.now()))).valueOrNull;
    final reservationsAsync = ref.watch(ownerReservationsProvider);
    final ticketsAsync = ref.watch(ownerTicketsProvider);

    Future<void> refresh() async {
      ref
        ..invalidate(ownerReservationsProvider)
        ..invalidate(ownerTicketsProvider);
      await ref.refresh(ownedPropertiesProvider.future).then((_) {}, onError: (_) {});
    }

    Widget body;
    if (p == null) {
      body = list.isLoading
          ? hrLoading(first: 160)
          : hrError(list.error ?? 'La propiedad no existe o ya no es tuya.', refresh);
    } else {
      final pr = report?.properties.where((r) => r.code == p.code).firstOrNull;
      final stays =
          (reservationsAsync.valueOrNull ?? const <Reservation>[])
              .where((r) => r.propertyId == p.id && _liveReservation(r))
              .toList()
            ..sort((a, b) => a.checkInDate.compareTo(b.checkInDate));
      final tickets = (ticketsAsync.valueOrNull ?? const <Ticket>[]).where((t) => t.propertyId == p.id).toList();
      final open = tickets.where(_openTicket).toList();
      final done = tickets.where((t) => !_openTicket(t)).take(3).toList();

      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ObjectTile(icon: p.typeIcon, tint: p.tint, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TintLabel(label: p.typeLabel, tint: p.tint),
                          const SizedBox(height: 6),
                          if (p.capacity.isNotEmpty)
                            Text(p.capacity, style: CustomTypography.body.copyWith(fontSize: 14.5)),
                        ],
                      ),
                    ),
                  ],
                ),
                if (p.address != null) ...[
                  const SizedBox(height: 14),
                  _Fact(icon: CustomIcons.location, text: p.address!),
                ],
                if (p.place.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _Fact(icon: CustomIcons.properties, text: p.place),
                ],
                if (p.assigned.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _Fact(icon: CustomIcons.people, text: 'Equipo asignado: ${p.assigned.join(', ')}'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader(title: 'Este mes'),
          const SizedBox(height: 8),
          MetricGrid(
            tiles: [
              MetricTile(
                icon: CustomIcons.reservations,
                label: 'Ocupación',
                value: '${pr?.occupancy ?? '–'}',
                suffix: pr == null ? null : '%',
              ),
              MetricTile(icon: CustomIcons.reservations, label: 'Noches reservadas', value: '${pr?.nights ?? '–'}'),
              MetricTile(icon: CustomIcons.cleaning, label: 'Limpiezas', value: '${pr?.cleanings ?? '–'}'),
              MetricTile(
                icon: CustomIcons.incident,
                label: 'Incidencias',
                value: '${pr?.tickets ?? '–'}',
                lowerIsBetter: true,
              ),
            ],
          ),
          const SizedBox(height: 22),
          SectionHeader(title: stays.isEmpty ? 'Próximas reservas' : 'Próximas reservas · ${stays.length}'),
          const SizedBox(height: 8),
          if (reservationsAsync.isLoading && stays.isEmpty)
            const Skeleton(height: 90)
          else if (stays.isEmpty)
            const EmptyState(
              icon: CustomIcons.reservations,
              title: 'Sin reservas',
              message: 'No hay llegadas en los próximos 60 días.',
            )
          else
            for (final r in stays.take(6)) ...[
              ReservationCard(
                reservation: r,
                focus: r.status == ReservationStatus.checkedIn ? ReservationFocus.departure : ReservationFocus.arrival,
                onTap: () => context.push('/reservations/${r.id}'),
              ),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 12),
          SectionHeader(title: open.isEmpty ? 'Incidencias' : 'Incidencias · ${open.length} abiertas'),
          const SizedBox(height: 8),
          if (ticketsAsync.isLoading && tickets.isEmpty)
            const Skeleton(height: 90)
          else if (tickets.isEmpty)
            const EmptyState(
              icon: CustomIcons.incident,
              title: 'Sin incidencias',
              message: 'Nadie ha reportado problemas en esta propiedad.',
            )
          else
            for (final t in [...open, ...done]) ...[
              TicketCard(ticket: t, onTap: () => context.push('/tickets/${t.id}')),
              const SizedBox(height: 10),
            ],
        ],
      );
    }

    return HrPage(title: p?.name ?? 'Propiedad', overline: p?.code, onRefresh: refresh, body: body);
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 18, color: CustomColors.tealMuted),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: CustomTypography.body.copyWith(fontSize: 14.5))),
    ],
  );
}
