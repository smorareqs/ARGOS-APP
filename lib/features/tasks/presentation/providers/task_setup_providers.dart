import 'package:argos_app/features/tasks/data/repositories/tasks_repository.dart';
import 'package:argos_app/features/tasks/models/task_detail.dart';
import 'package:argos_app/features/tasks/models/task_team.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'task_setup_providers.g.dart';

/// Plantillas de tareas, las más usadas primero.
@riverpod
Future<List<TaskTemplate>> taskTemplates(Ref ref) => ref.watch(tasksRepositoryProvider).templates();

/// Checklists que copian las limpiezas de cada propiedad.
@riverpod
Future<List<ChecklistTemplate>> checklistTemplates(Ref ref) => ref.watch(tasksRepositoryProvider).checklists();

/// A quiénes se les puede asignar una tarea.
@riverpod
Future<List<TaskAssignee>> taskAssignables(Ref ref) => ref.watch(tasksRepositoryProvider).assignables();
