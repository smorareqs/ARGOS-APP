import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/core/network/dio_client.dart';
import 'package:argos_app/features/inventory/models/linens.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Blancos, compras con factura y control de sucios. Todo necesita conexión:
/// la bodega confirma cada movimiento.
class LinensRepository {
  LinensRepository(this._dio);

  final Dio _dio;

  Future<List<Linen>> linens() async =>
      [for (final j in _list(await _call(() => _dio.get<dynamic>('/inventory/linens')))) Linen.fromJson(j)];

  Future<LaundryBoard> laundry() async =>
      LaundryBoard.fromJson(_map(await _call(() => _dio.get<dynamic>('/inventory/laundry'))));

  /// [source]: `stock`, `custody`, `dirty` o `washing`. Todo o nada.
  Future<void> moveLaundry(
    LaundryAction action, {
    required String warehouseId,
    required String source,
    required Map<String, int> items,
    String? note,
  }) => _call(
    () => _dio.post<dynamic>(
      '/inventory/laundry',
      data: {
        'action': action.name,
        'warehouse_id': warehouseId,
        'source': source,
        'items': [
          for (final e in items.entries)
            if (e.value > 0) {'item_id': e.key, 'qty': e.value},
        ],
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ),
  );

  Future<List<Purchase>> purchases() async =>
      [for (final j in _list(await _call(() => _dio.get<dynamic>('/inventory/purchases')))) Purchase.fromJson(j)];

  Future<void> createPurchase({
    required DateTime purchasedOn,
    required String supplier,
    required List<PurchaseDraftLine> lines,
    required List<String> invoiceFileIds,
    String? warehouseId,
    String? invoiceNumber,
    String? note,
  }) => _call(
    () => _dio.post<dynamic>(
      '/inventory/purchases',
      data: {
        'warehouse_id': ?warehouseId,
        'purchased_on': _day(purchasedOn),
        'supplier': supplier.trim(),
        if (invoiceNumber != null && invoiceNumber.trim().isNotEmpty) 'invoice_number': invoiceNumber.trim(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        if (invoiceFileIds.isNotEmpty) 'invoice_file_ids': invoiceFileIds,
        'items': [for (final l in lines) l.toJson()],
      },
    ),
  );

  Future<void> updatePurchase(
    String id, {
    DateTime? purchasedOn,
    String? supplier,
    String? invoiceNumber,
    String? note,
    List<String> addInvoiceFileIds = const [],
  }) => _call(
    () => _dio.patch<dynamic>(
      '/inventory/purchases/$id',
      data: {
        if (purchasedOn != null) 'purchased_on': _day(purchasedOn),
        'supplier': ?supplier,
        if (invoiceNumber != null) 'invoice_number': invoiceNumber.isEmpty ? null : invoiceNumber,
        if (note != null) 'note': note.isEmpty ? null : note,
        if (addInvoiceFileIds.isNotEmpty) 'add_invoice_file_ids': addInvoiceFileIds,
      },
    ),
  );

  Future<void> voidPurchase(String id) => _call(() => _dio.post<dynamic>('/inventory/purchases/$id/void'));

  Future<void> updateItem(String id, {required String name, required String unit, required int min}) =>
      _call(() => _dio.patch<dynamic>('/inventory/items/$id', data: {'name': name, 'unit': unit, 'min': min}));

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  static Iterable<Map<String, dynamic>> _list(Object? v) =>
      (v as List? ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m));

  static Future<Object?> _call(Future<Response<dynamic>> Function() fn) async {
    try {
      return (await fn()).data;
    } on DioException catch (e) {
      final api = ApiException.fromDio(e);
      if (api != null) throw api;
      rethrow;
    }
  }
}

final linensRepositoryProvider = Provider<LinensRepository>((ref) => LinensRepository(ref.watch(dioClientProvider)));

final linensProvider = FutureProvider.autoDispose<List<Linen>>((ref) => ref.watch(linensRepositoryProvider).linens());

final laundryProvider = FutureProvider.autoDispose<LaundryBoard>((ref) => ref.watch(linensRepositoryProvider).laundry());

final purchasesProvider = FutureProvider.autoDispose<List<Purchase>>(
  (ref) => ref.watch(linensRepositoryProvider).purchases(),
);

