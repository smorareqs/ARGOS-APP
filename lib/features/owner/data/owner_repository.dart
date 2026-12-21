import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/network/dio_client.dart';
import 'package:argos_app/features/hospitality/data/hospitality_repository.dart';
import 'package:argos_app/features/hospitality/models/reservation.dart';
import 'package:argos_app/features/owner/models/owned_property.dart';
import 'package:argos_app/features/tickets/data/tickets_repository.dart';
import 'package:argos_app/features/tickets/models/ticket.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Mis propiedades: el backend ya limita `GET /properties` a las del
/// propietario.
class OwnerRepository {
  OwnerRepository(this._dio);

  final Dio _dio;

  Future<List<OwnedProperty>> properties() async {
    try {
      final data = (await _dio.get<dynamic>('/properties', queryParameters: {'limit': 200})).data;
      final items = data is Map ? data['items'] as List? ?? const [] : const [];
      return [
        for (final it in items)
          if (it is Map) OwnedProperty.fromJson(Map<String, dynamic>.from(it)),
      ]..sort((a, b) => a.code.compareTo(b.code));
    } on DioException catch (e) {
      throw ApiException.fromDio(e) ?? e;
    }
  }
}

final ownerRepositoryProvider = Provider<OwnerRepository>((ref) => OwnerRepository(ref.watch(dioClientProvider)));

final ownedPropertiesProvider = FutureProvider.autoDispose<List<OwnedProperty>>(
  (ref) => ref.watch(ownerRepositoryProvider).properties(),
);

/// Reservas de los próximos 60 días (y las en curso) de mis propiedades.
final ownerReservationsProvider = FutureProvider.autoDispose<List<Reservation>>((ref) {
  final today = DateTime.now();
  final from = DateTime(today.year, today.month, today.day);
  return ref.watch(hospitalityRepositoryProvider).reservations(from, from.add(const Duration(days: 60)));
});

/// Incidencias de mis propiedades.
final ownerTicketsProvider = FutureProvider.autoDispose<List<Ticket>>(
  (ref) => ref.watch(ticketsRepositoryProvider).list(),
);
