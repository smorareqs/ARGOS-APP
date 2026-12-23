import 'package:argos_app/features/settings/data/mock/mock_default_roles.dart';
import 'package:argos_app/features/settings/models/role_templates.dart';
import 'package:argos_app/features/shell/models/shell_tab.dart';
import 'package:flutter_test/flutter_test.dart';

const _everything = {'reservations': true, 'parking': true, 'shared_areas': true};

/// Con los permisos con los que viene el rol, salvo que se den otros.
Set<String> _permissions(String role, Set<String>? permissions) =>
    permissions ?? {for (final r in mockDefaultRoles) if (r.key == role) ...r.permissions};

List<String> _labels(String role, {Set<String>? permissions, Map<String, bool> features = const {}}) =>
    tabsFor(roleKey: role, permissions: _permissions(role, permissions), features: features).map((t) => t.label).toList();

List<String> _sections(String role, {Set<String>? permissions, Map<String, bool> features = _everything}) =>
    sectionsFor(roleKey: role, permissions: _permissions(role, permissions), features: features)
        .map((t) => t.label)
        .toList();

void main() {
  test('destinos por rol (ux-ui.md §4.1)', () {
    expect(_labels('cleaner'), ['Hoy', 'Semana', 'Inventario', 'Alertas', 'Perfil']);
    expect(_labels('maintenance'), ['Hoy', 'Tickets', 'Inventario', 'Alertas', 'Perfil']);
    expect(_labels('owner'), ['Mis propiedades', 'Reportes', 'Perfil']);
  });

  test('roles de área de la fase 7', () {
    expect(_labels('housekeeper'), ['Hoy', 'Equipo', 'Alertas', 'Más']);
    expect(_labels('housekeeper', features: _everything), ['Hoy', 'Equipo', 'Reservas', 'Alertas', 'Más']);
    expect(_labels('maintenance_lead'), ['Hoy', 'Tickets', 'Equipo', 'Alertas', 'Más']);
  });

  test('Reservas y las demás banderas de la empresa', () {
    for (final role in ['supervisor', 'admin']) {
      expect(_labels(role, features: _everything), ['Hoy', 'Equipo', 'Reservas', 'Alertas', 'Más']);
      expect(_labels(role), ['Hoy', 'Equipo', 'Alertas', 'Más']);
    }
    expect(_labels('security', features: _everything), ['Seguridad', 'Alarmas', 'Áreas', 'Alertas', 'Perfil']);
    expect(_labels('security', features: {'reservations': true}), ['Seguridad', 'Alarmas', 'Alertas', 'Perfil']);
  });

  test('un rol del sistema al que le quitan un permiso pierde esa pestaña', () {
    expect(_labels('cleaner', permissions: {'tasks.read', 'tasks.execute'}), ['Hoy', 'Semana', 'Alertas', 'Perfil']);
  });

  test('lo que no cabe en la barra queda en Más o en Perfil', () {
    expect(_sections('admin'), ['Seguridad', 'Parqueos', 'Tickets', 'Inventario', 'Áreas', 'Alarmas']);
    expect(_sections('security'), ['Parqueos', 'Reservas']);
    expect(_sections('owner'), isEmpty);
    expect(_sections('admin', features: const {}), ['Tickets', 'Inventario']);
  });

  test('puestos que crea la empresa', () {
    List<String> tabs(String name) => _labels(
      name,
      permissions: roleTemplates.firstWhere((t) => t.name == name).permissions,
      features: _everything,
    );
    expect(tabs('Parqueos'), ['Parqueos', 'Reservas', 'Alertas', 'Perfil']);
    expect(tabs('Recepción'), ['Parqueos', 'Reservas', 'Áreas', 'Alertas', 'Perfil']);
    expect(tabs('Bodega y lavandería'), ['Inventario', 'Alertas', 'Perfil']);
    // Con más de tres destinos, el resto va en Más.
    const wide = {'tasks.read', 'tasks.assign', 'parking.read', 'reservations.read', 'inventory.read'};
    expect(_labels('jefe', permissions: wide, features: _everything), ['Hoy', 'Parqueos', 'Reservas', 'Alertas', 'Más']);
    expect(_sections('jefe', permissions: wide), ['Equipo', 'Inventario']);
  });

  test('rol personalizado: destinos según permisos', () {
    expect(_labels('jardinero', permissions: {'tasks.execute'}), ['Hoy', 'Alertas', 'Perfil']);
    expect(
      _labels('coordinador', permissions: {'tasks.read', 'tasks.assign'}),
      ['Hoy', 'Equipo', 'Alertas', 'Perfil'],
    );
    expect(_labels('consulta', permissions: const {}), ['Alertas', 'Perfil']);
  });

  test('ids de ruta únicos', () {
    final ids = ShellTab.values.map((t) => t.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
  });
}
