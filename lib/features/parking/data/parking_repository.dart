import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/network/dio_client.dart';
import 'package:argos_app/core/realtime/realtime_providers.dart';
import 'package:argos_app/features/hospitality/data/hospitality_repository.dart';
import 'package:argos_app/features/parking/models/parking.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Parqueos para el personal. Asignar y liberar es de [HospitalityRepository],
/// que también lo usa la ficha de la reserva.
class ParkingRepository {
  ParkingRepository(this._dio);

  final Dio _dio;

  Future<List<ParkingSpace>> spaces() async =>
      _list(await _call(() => _dio.get<dynamic>('/parking/spaces')), ParkingSpace.fromJson);

  /// Estancias sin parqueo de los próximos 14 días.
  Future<List<ParkingStay>> stays() async =>
      _list(await _call(() => _dio.get<dynamic>('/parking/assignable-stays')), ParkingStay.fromJson);

  Future<void> setBlocked(String spaceId, {required bool blocked}) =>
      _call(() => _dio.patch<dynamic>('/parking/spaces/$spaceId', data: {'blocked': blocked}));

  static List<T> _list<T>(Object? data, T Function(Map<String, dynamic>) parse) => [
    for (final it in data is List ? data : const [])
      if (it is Map) parse(Map<String, dynamic>.from(it)),
  ];

  static Future<Object?> _call(Future<Response<dynamic>> Function() request) async {
    try {
      return (await request()).data;
    } on DioException catch (e) {
      final api = ApiException.fromDio(e);
      if (api != null) throw api;
      rethrow;
    }
  }
}

final parkingRepositoryProvider = Provider<ParkingRepository>((ref) => ParkingRepository(ref.watch(dioClientProvider)));

/// Los espacios y quién los ocupa hoy.
final parkingTodayProvider = FutureProvider.autoDispose<List<ParkingRow>>((ref) async {
  ref.listen(realtimeMessagesProvider, (_, next) {
    if ((next.valueOrNull?.type ?? '').startsWith('reservation.')) ref.invalidateSelf();
  });
  final now = DateTime.now();
  final spaces = ref.watch(parkingRepositoryProvider).spaces();
  final assignments = ref.watch(hospitalityRepositoryProvider).assignments(now, now);
  final (s, a) = await (spaces, assignments).wait;
  return parkingRows(s, a, now);
});

final parkingStaysProvider = FutureProvider.autoDispose<List<ParkingStay>>(
  (ref) => ref.watch(parkingRepositoryProvider).stays(),
);
