import 'dart:io';
import 'dart:ui' as ui;

import 'package:argos_app/core/theme/app_theme.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/hr/presentation/pages/metrics_pages.dart';
import 'package:argos_app/features/tasks/data/repositories/tasks_repository.dart';
import 'package:argos_app/features/tasks/models/task_summary.dart';
import 'package:argos_app/features/tasks/models/task_team.dart';
import 'package:argos_app/features/tasks/presentation/pages/task_detail_page.dart';
import 'package:argos_app/features/tasks/presentation/pages/task_execution_page.dart';
import 'package:argos_app/features/tasks/presentation/pages/task_form_page.dart';
import 'package:argos_app/features/tasks/presentation/pages/task_templates_page.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/harness.dart';

/// Con ARGOS_SHOTS=carpeta guarda una imagen de cada pantalla.
final _shots = Platform.environment['ARGOS_SHOTS'];

/// La letra de prueba de Flutter es cuadrada y mucho más ancha que la real;
/// con Roboto en su lugar las medidas (y las imágenes) son las de un teléfono.
Future<void> _loadFonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  const text = ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold'];
  const fonts = {
    'Verdana': text,
    'Roboto': text,
    'MaterialIcons': ['MaterialIcons-Regular'],
  };
  for (final MapEntry(key: family, value: files) in fonts.entries) {
    final loader = FontLoader(family);
    for (final name in files) {
      final file = [File('$dir/$name.ttf'), File('$dir/$name.otf')].firstWhere((f) => f.existsSync());
      loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('el punto dice qué foto pide y viaja igual al servidor', () {
    final item = DraftItem.fromJson(const {
      'section': 'Habitación',
      'text': 'Limpiar cama',
      'requires_photo': true,
      'requires_before_after': true,
    });
    expect(item.photo, PhotoRule.beforeAfter);
    expect(item.copyWith(photo: PhotoRule.none).toJson(), {
      'section': 'Habitación',
      'text': 'Limpiar cama',
      'requires_photo': false,
      'requires_before_after': false,
    });
  });

  test('una devolución por área solo le suma tiempo a quien le toca', () {
    Map<String, dynamic> task(String viewer) => {
      'id': 't1',
      'status': 'returned',
      'assignee_id': 'u-marta',
      'assignee_name': 'Marta Díaz',
      'viewer_id': viewer,
      'my_helper_id': viewer == 'u-ana' ? 'u-ana' : null,
      'helpers': [
        {
          'user_id': 'u-ana',
          'name': 'Ana López',
          'areas': ['Baño'],
        },
      ],
      'returned_areas': ['Baño'],
      'returned_to': ['u-ana'],
      'work': [
        {'user_id': viewer, 'name': 'x', 'seconds': 600, 'rework_seconds': 0},
      ],
      'timeline': [
        {'at': '2026-10-22T15:00:00Z', 'type': 'returned', 'text': 'Devuelta'},
      ],
    };
    Map<String, dynamic> workAfter(String viewer) {
      final now = DateTime.utc(2026, 10, 22, 16);
      // El segundo cambio llega con su propia hora del teléfono.
      var json = applyLocal(task(viewer), 'POST', '/tasks/t1/start', const {'at': '2026-10-22T15:30:00Z'}, now);
      json = applyLocal(json, 'POST', '/tasks/t1/my-part', const {'done': true, 'at': '2026-10-22T15:45:00Z'}, now);
      return ((json['work'] as List).single as Map).cast<String, dynamic>();
    }

    expect((workAfter('u-ana')['seconds'], workAfter('u-ana')['rework_seconds']), (1500, 900));
    expect((workAfter('u-marta')['seconds'], workAfter('u-marta')['rework_seconds']), (600, 0));
  });

  testWidgets('crear en equipo, trabajar por áreas y cerrar mi parte', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final harness = Harness();
    final container = harness.container();
    final session = container.read(sessionControllerProvider.notifier);
    final repo = container.read(tasksRepositoryProvider);
    final today = harness.clock.now();
    Future<void> login(String email) async {
      await session.login(email, demoPassword);
      final state = container.read(sessionControllerProvider);
      if (state is AuthChoosingTenant) {
        final costa = state.memberships.firstWhere((m) => m.tenantName.contains('Costa'));
        await session.chooseTenant(costa.tenantId, remember: false);
      }
      session.finishQuickUnlockOffer();
    }

    final boundary = GlobalKey();
    Future<void> show(Widget page, String shot) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: RepaintBoundary(
            key: boundary,
            child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.light, home: page),
          ),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      if (_shots == null) return;
      await tester.runAsync(() async {
        final image = await (boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_shots/$shot.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    late String id;
    late TaskTemplate template;
    await tester.runAsync(() async {
      await booted(container);
      await login('sofia@argos.demo');
      template = (await repo.templates()).single;
      id = await repo.create({
        'type': 'touch_up',
        'property_id': 'prop-lau-01',
        'date': '${today.year}-${'${today.month}'.padLeft(2, '0')}-${'${today.day}'.padLeft(2, '0')}',
        'start': '09:00',
        'end': '10:30',
        'assignee_id': 'u-marta',
        'template_id': template.id,
        'helpers': [
          {
            'user_id': 'u-ana',
            'areas': ['Baño'],
          },
        ],
        'items': [
          const DraftItem(section: 'Habitación', text: 'Limpiar cama', photo: PhotoRule.beforeAfter).toJson(),
          const DraftItem(section: 'Baño', text: 'Desinfectar').toJson(),
        ],
      });
      // Ajustar el checklist y el equipo antes de empezar.
      final draft = (await repo.detail(id)).task;
      expect(draft.canManage, isTrue);
      await repo.setHelpers(id, [draft.summary.helpers.single.copyWith(areas: const ['Baño'])]);
    });

    await show(TaskFormPage(template: template), 'form');
    expect(find.text('Nueva tarea'), findsOneWidget);
    expect(find.text('Cama y baño exprés'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Agregar subempleado'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Marta Díaz'), findsOneWidget);
    await show(const TaskTemplatesPage(), 'templates');
    expect(find.textContaining('equipo de 2'), findsOneWidget);
    await show(const ChecklistsPage(), 'checklists');
    expect(find.text('Limpieza estándar'), findsOneWidget);
    await show(ChecklistEditPage(items: template.items, taskId: id), 'checklist-edit');
    expect(find.text('Antes y después'), findsWidgets);
    await tester.tap(find.text('Cambiar sábanas y fundas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Una foto').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Guardar punto'));
    await tester.tap(find.text('Guardar punto'));
    await tester.pumpAndSettle();
    expect(find.text('Una foto'), findsNWidgets(template.items.where((i) => i.photo == PhotoRule.single).length + 1));
    await show(TaskDetailPage(taskId: id), 'detail');
    expect(find.text('Encargado general'), findsOneWidget);
    expect(find.text('Ajustar'), findsOneWidget);

    // El supervisor abre a una persona y ve su tiempo por área.
    await show(const TeamMetricsPage(), 'team-metrics');
    await tester.tap(find.text('Marta Díaz'));
    await tester.pumpAndSettle();
    expect(find.text('TIEMPO POR ÁREA'), findsOneWidget);
    expect(find.text('Baño'), findsOneWidget);
    Navigator.of(tester.element(find.text('TIEMPO POR ÁREA'))).pop();
    await tester.pumpAndSettle();

    // Ana es subempleada: ve la tarea en su día y solo marca el baño.
    await tester.runAsync(() async {
      await session.logout();
      await login('ana@argos.demo');
      final mine = (await repo.agenda(today)).tasks.firstWhere((t) => t.id == id);
      expect(mine.label, 'Cama y baño exprés');
      var task = (await repo.detail(id)).task;
      expect((task.canExecute, task.canClose), (true, false));
      expect((task.canTouch('Baño'), task.canTouch('Habitación')), (true, false));
      expect(task.ownersOf('Baño'), ['Ana López']);
      expect(task.ownersOf('Habitación'), ['Marta Díaz']);
      task = await repo.start(task, lat: 14.6, lng: -90.5);
      expect(task.myWork!.running, isTrue);
      harness.clock.advance(const Duration(minutes: 20));
      expect(task.summary.status, TaskStatus.inProgress);
      task = await repo.setItem(task, task.items.last.id, isDone: true);
      task = await repo.setMyPart(task, done: true);
      expect(task.me!.doneAt, isNotNull);
      expect(task.myWork!.running, isFalse);
    });
    await show(TaskExecutionPage(taskId: id), 'execution');
    expect(find.text('Reabrir mi parte'), findsOneWidget);
    expect(find.text('Mi tiempo · detenido'), findsOneWidget);
    expect(find.textContaining('Cerrar'), findsNothing);
    expect(find.byType(ChecklistItemRow), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
