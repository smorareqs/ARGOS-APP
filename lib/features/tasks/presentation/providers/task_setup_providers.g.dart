// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'task_setup_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$taskTemplatesHash() => r'c96aaf26c7f4f12067f9d72812935657a51c11c4';

/// Plantillas de tareas, las más usadas primero.
///
/// Copied from [taskTemplates].
@ProviderFor(taskTemplates)
final taskTemplatesProvider =
    AutoDisposeFutureProvider<List<TaskTemplate>>.internal(
      taskTemplates,
      name: r'taskTemplatesProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$taskTemplatesHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef TaskTemplatesRef = AutoDisposeFutureProviderRef<List<TaskTemplate>>;
String _$checklistTemplatesHash() =>
    r'38d5781a4ecbcef6baf83454259af48b7d3f35c9';

/// Checklists que copian las limpiezas de cada propiedad.
///
/// Copied from [checklistTemplates].
@ProviderFor(checklistTemplates)
final checklistTemplatesProvider =
    AutoDisposeFutureProvider<List<ChecklistTemplate>>.internal(
      checklistTemplates,
      name: r'checklistTemplatesProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$checklistTemplatesHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef ChecklistTemplatesRef =
    AutoDisposeFutureProviderRef<List<ChecklistTemplate>>;
String _$taskAssignablesHash() => r'e6d6e2cd543cb438178a05ece2abcb1f3382c012';

/// A quiénes se les puede asignar una tarea.
///
/// Copied from [taskAssignables].
@ProviderFor(taskAssignables)
final taskAssignablesProvider =
    AutoDisposeFutureProvider<List<TaskAssignee>>.internal(
      taskAssignables,
      name: r'taskAssignablesProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$taskAssignablesHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef TaskAssignablesRef = AutoDisposeFutureProviderRef<List<TaskAssignee>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
