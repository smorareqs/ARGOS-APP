import 'package:argos_app/features/tasks/data/task_queue_repository.dart';
import 'package:argos_app/features/tasks/presentation/pages/task_queue_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/harness.dart';
import '../notifications/inbox_test.dart' show signedIn;

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  final noon = DateTime(2026, 12, 23, 13);

  test('la cola separa listas, en proceso, ocupadas y terminadas; las listas por hora de salida', () async {
    final c = await signedIn(Harness(now: noon), 'sofia@argos.demo');
    final repo = c.read(taskQueueRepositoryProvider);
    final q = await repo.queue();
    final all = [...q.waiting, ...q.ready, ...q.inProgress, ...q.done];
    expect(all, isNotEmpty);
    expect(all.map((e) => e.task.type.wire), isNot(contains('maintenance')));
    for (final e in q.ready) {
      expect(e.readyAt, isNotNull);
    }
    final times = [for (final e in q.ready) e.readyAt!];
    expect(times, orderedEquals([...times]..sort()));

    // Una que espera sin reserva se marca lista y pasa a "Listas".
    final waiting = q.waiting.where((e) => e.reservation == null).firstOrNull;
    if (waiting != null) {
      await repo.markReady(waiting.task.id);
      final after = await repo.queue();
      expect(after.ready.map((e) => e.task.id), contains(waiting.task.id));
    }
    c.dispose();
  });

  testWidgets('la pantalla de la cola carga sin desbordes', (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late ProviderContainer c;
    await tester.runAsync(() async => c = await signedIn(Harness(now: noon), 'ana@argos.demo'));
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: TaskQueuePage())));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(find.text('Cola de hoy'), findsOneWidget);
    expect(find.text('Tomar la siguiente'), findsOneWidget);
  });
}
