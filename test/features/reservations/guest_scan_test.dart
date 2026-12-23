import 'dart:typed_data';

import 'package:argos_app/features/hospitality/data/hospitality_repository.dart';
import 'package:argos_app/features/hospitality/models/reservation.dart';
import 'package:argos_app/features/reservations/data/dpi_parser.dart';
import 'package:argos_app/features/reservations/data/dpi_scanner.dart';
import 'package:argos_app/features/reservations/presentation/widgets/reservation_sheets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/harness.dart';
import '../notifications/inbox_test.dart' show signedIn;

class _FakeScanner extends DpiScanner {
  _FakeScanner(this.data);

  DpiData? data;

  @override
  Future<Uint8List?> takePhoto(BuildContext context, {String? propertyCode}) async => Uint8List(4);

  @override
  Future<DpiData> read(Uint8List photo) async => data ?? (throw const FormatException('ilegible'));
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  late ProviderContainer container;
  late ReservationDetail detail;

  Future<void> openSheet(WidgetTester tester, _FakeScanner scanner, {String reservation = 'res-vega'}) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      container = await signedIn(Harness(), 'sofia@argos.demo');
      detail = await container.read(hospitalityRepositoryProvider).detail(reservation);
    });
    final scoped = ProviderContainer(parent: container, overrides: [dpiScannerProvider.overrideWithValue(scanner)]);
    addTearDown(scoped.dispose);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(onPressed: () => showGuestSheet(context, detail: detail), child: const Text('abrir')),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: scoped, child: MaterialApp.router(routerConfig: router)));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> scan(WidgetTester tester, String button) async {
    await tester.tap(find.text(button));
    await tester.pump();
    for (var i = 0; i < 100 && find.text('Leyendo el DPI…').evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump();
  }

  testWidgets('la foto llena número y nombre, y avisa si hay que revisar', (tester) async {
    final scanner = _FakeScanner(null);
    await openSheet(tester, scanner);

    await scan(tester, 'Llenar con foto del DPI');
    expect(find.textContaining('No se pudo leer el DPI'), findsOneWidget);

    scanner.data = const DpiData(number: '1234567840101', fullName: 'Ana Pérez');
    await scan(tester, 'Repetir la foto del DPI');
    expect(find.text('1234567840101'), findsOneWidget);
    expect(find.textContaining('Revisa el número'), findsOneWidget);

    scanner.data = const DpiData(number: '1234567890101', numberVerified: true, fullName: 'Ana Lucía Pérez');
    await scan(tester, 'Repetir la foto del DPI');
    expect(find.text('1234567890101'), findsOneWidget);
    expect(find.text('Ana Lucía Pérez'), findsOneWidget);
    expect(find.textContaining('Datos leídos del DPI'), findsOneWidget);

    // Con pasaporte no aparece.
    await tester.tap(find.text('Pasaporte'));
    await tester.pumpAndSettle();
    expect(find.textContaining('foto del DPI'), findsNothing);
  });

  testWidgets('huésped que vuelve: trae su contacto y guardar no lo borra', (tester) async {
    await openSheet(
      tester,
      _FakeScanner(const DpiData(number: '048392017', numberVerified: true, fullName: 'Tomás Reyes')),
    );
    await scan(tester, 'Llenar con foto del DPI');
    expect(find.textContaining('Ya registrado: Tomás Reyes'), findsOneWidget);
    expect(find.text('tomas.reyes@correo.sv'), findsOneWidget);

    // Aunque alguien borre el correo en pantalla, el guardado se conserva.
    await tester.enterText(find.text('tomas.reyes@correo.sv'), '');
    final save = find.text('Solo guardar').evaluate().isEmpty ? find.text('Guardar') : find.text('Solo guardar');
    await tester.tap(save);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    final after = await tester.runAsync(() => container.read(hospitalityRepositoryProvider).detail('res-vega'));
    final tomas = after!.guests.firstWhere((g) => g.fullName == 'Tomás Reyes');
    expect(tomas.email, 'tomas.reyes@correo.sv');
  });
}
