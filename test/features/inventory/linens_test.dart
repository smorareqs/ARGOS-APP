import 'package:argos_app/core/network/api_exception.dart';
import 'package:argos_app/features/inventory/data/inventory_repository.dart';
import 'package:argos_app/features/inventory/data/linens_repository.dart';
import 'package:argos_app/features/inventory/models/linens.dart';
import 'package:argos_app/features/inventory/models/my_inventory.dart';
import 'package:argos_app/features/inventory/presentation/pages/inventory_page.dart';
import 'package:argos_app/features/inventory/presentation/pages/linen_detail_page.dart';
import 'package:argos_app/features/inventory/presentation/pages/purchase_form_page.dart';
import 'package:argos_app/features/inventory/presentation/pages/purchase_pages.dart';
import 'package:argos_app/features/tasks/data/repositories/tasks_repository.dart';
import 'package:argos_app/features/tasks/models/task_summary.dart';
import 'package:argos_app/features/tasks/presentation/pages/task_close_page.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/harness.dart';
import '../notifications/inbox_test.dart' show signedIn;

const _supervisor = 'sofia@argos.demo';
const _cleaner = 'ana@argos.demo';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<ProviderContainer> _open(WidgetTester tester, String email, Widget page, {double height = 1800}) async {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(now: DateTime.now());
  late ProviderContainer c;
  await tester.runAsync(() async => c = await signedIn(harness, email));
  await tester.pumpWidget(UncontrolledProviderScope(container: c, child: MaterialApp(home: page)));
  await _settle(tester);
  return c;
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('datos', () {
    test('una compra suma a la bodega y da el último precio; anularla lo revierte', () async {
      final c = await signedIn(Harness(now: DateTime.now()), _supervisor);
      final repo = c.read(linensRepositoryProvider);
      await repo.createPurchase(
        purchasedOn: DateTime.now(),
        supplier: ' Mayab ',
        lines: const [
          PurchaseDraftLine(name: 'Edredón king', category: InventoryCategory.linens, unit: 'unidad', qty: 5, unitCost: 410.5),
        ],
        invoiceFileIds: const [],
        invoiceNumber: 'A-1',
      );
      Future<Linen> edredon() async => (await repo.linens()).singleWhere((l) => l.name == 'Edredón king');
      expect((await edredon()).available, 5);
      expect((await edredon()).lastCost, 410.5);
      expect((await edredon()).lastSupplier, 'Mayab');
      final p = (await repo.purchases()).firstWhere((p) => p.supplier == 'Mayab');
      expect(p.total, 2052.5);

      await repo.voidPurchase(p.id);
      expect((await edredon()).available, 0);
      expect((await edredon()).lastCost, isNull);
      await expectLater(repo.voidPurchase(p.id), throwsA(isA<ApiException>()));
    });

    test('limpieza ve los disponibles pero no el precio ni las compras', () async {
      final c = await signedIn(Harness(now: DateTime.now()), _cleaner);
      final repo = c.read(linensRepositoryProvider);
      final linens = await repo.linens();
      expect(linens, isNotEmpty);
      expect(linens.every((l) => l.lastCost == null && l.lastSupplier == null), isTrue);
      await expectLater(repo.purchases(), throwsA(isA<ApiException>()));
    });

    test('custodia → sucio → lavandería → limpio', () async {
      final c = await signedIn(Harness(now: DateTime.now()), _cleaner);
      final repo = c.read(linensRepositoryProvider);
      Future<Linen> towel() async => (await repo.linens()).singleWhere((l) => l.itemId == 'it-toa-ban');
      final start = await towel();
      Future<void> move(LaundryAction a, String source, int qty) =>
          repo.moveLaundry(a, warehouseId: 'wh-central', source: source, items: {'it-toa-ban': qty});
      await move(LaundryAction.soiled, 'custody', 4);
      await move(LaundryAction.wash, 'dirty', 4);
      await move(LaundryAction.clean, 'washing', 3);
      final end = await towel();
      expect(end.custody, start.custody - 4);
      expect(end.dirty, start.dirty);
      expect(end.washing, start.washing + 1);
      expect(end.available, start.available + 3);
      expect(end.total, start.total);
      await expectLater(move(LaundryAction.clean, 'washing', 50), throwsA(isA<ApiException>()));
    });
  });

  group('pantallas', () {
    testWidgets('supervisión ve precio y compras; limpieza no', (tester) async {
      await _open(tester, _supervisor, const InventoryPage());
      await tester.tap(find.text('Blancos'));
      await _settle(tester);
      expect(find.text('Nueva compra'), findsOneWidget);
      expect(find.textContaining('Cemaco Pradera'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await _open(tester, _cleaner, const InventoryPage());
      await tester.tap(find.text('Blancos'));
      await _settle(tester);
      expect(find.text('Juego de sábanas queen'), findsOneWidget);
      expect(find.text('Nueva compra'), findsNothing);
      expect(find.textContaining('Cemaco'), findsNothing);
    });

    testWidgets('marcar sucios desde mi custodia', (tester) async {
      final c = await _open(tester, _cleaner, const InventoryPage());
      await tester.ensureVisible(find.text('Sucios'));
      await tester.pump();
      await tester.tap(find.text('Sucios'));
      await _settle(tester);
      expect(find.text('Por lavar'), findsOneWidget);
      expect(find.text('Dar de baja por mancha o daño'), findsNothing);
      await tester.tap(find.text('Marcar sucios'));
      await _settle(tester);
      expect(find.text('Los que tengo yo'), findsOneWidget);
      // El jabón en custodia no se lava.
      expect(find.text('Jabón de tocador'), findsNothing);
      await tester.tap(find.text('Todos'));
      await tester.pump();
      await tester.tap(find.text('Marcar sucios · 10'));
      await _settle(tester);
      final mine = await tester.runAsync(() => c.read(inventoryRepositoryProvider).mine());
      expect(mine!.$1.custody.where((e) => e.washable), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('registrar una compra de un artículo nuevo', (tester) async {
      final c = await _open(tester, _supervisor, const PurchaseFormPage());
      expect(find.text('Agrega lo que compraste'), findsOneWidget);
      await tester.tap(find.text('Agregar artículo'));
      await _settle(tester);
      Future<void> write(String hint, String text) => tester.enterText(find.widgetWithText(AppTextField, hint), text);
      await write('Sábana queen, toalla de baño…', 'Funda king');
      await write('0', '12');
      await write('0.00', '35,50');
      await tester.pump();
      await tester.tap(find.text('Agregar a la compra'));
      await _settle(tester);
      expect(find.textContaining('nuevo'), findsOneWidget);
      expect(find.text('Escribe el lugar de compra'), findsOneWidget);
      await write('Tienda o proveedor', 'Cemaco');
      await tester.pump();
      expect(find.text('Guardar compra · Q426'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final button = tester.widget<PrimaryButton>(find.byType(PrimaryButton).last);
      expect(button.onPressed, isNotNull);
      expect(c.read(linensRepositoryProvider), isNotNull);
    });

    testWidgets('detalle de un blanco y de una compra', (tester) async {
      await _open(tester, _supervisor, const LinenDetailPage(itemId: 'it-sab-que'));
      expect(find.text('Última compra'), findsOneWidget);
      expect(find.text('Q285 c/u'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _supervisor, const PurchaseDetailPage(purchaseId: 'pu-1'));
      expect(find.text('Número A-10482'), findsOneWidget);
      expect(find.text('Q2820'), findsOneWidget);
      expect(find.text('Anular compra'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('al cerrar una limpieza lo devuelto va sucio y se puede bajar', (tester) async {
      tester.view.physicalSize = const Size(390, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = Harness();
      late ProviderContainer c;
      late TaskSummary running;
      await tester.runAsync(() async {
        c = await signedIn(harness, _cleaner);
        final agenda = await c.read(tasksRepositoryProvider).agenda(harness.clock.now());
        running = agenda.tasks.firstWhere((t) => t.status == TaskStatus.inProgress);
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: MaterialApp(home: TaskClosePage(taskId: running.id))),
      );
      await _settle(tester);
      expect(find.text('DE ESOS, VAN SUCIOS'), findsNothing);
      await tester.tap(find.text('Devolver todo'));
      await tester.pump();
      final towels = find.byWidgetPredicate((w) => w is QuantityRow && w.name == 'Toalla de baño');
      expect(tester.widget<QuantityRow>(towels).soiled, 6);
      tester.widget<QuantityRow>(towels).onSoiledChanged!(2);
      await tester.pump();
      expect(tester.widget<QuantityRow>(towels).soiled, 2);
      tester.widget<QuantityRow>(towels).onReturnedChanged!(1);
      await tester.pump();
      expect(tester.widget<QuantityRow>(towels).soiled, 1);
      final soap = find.byWidgetPredicate((w) => w is QuantityRow && w.name == 'Jabón de tocador');
      expect(tester.widget<QuantityRow>(soap).onSoiledChanged, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
