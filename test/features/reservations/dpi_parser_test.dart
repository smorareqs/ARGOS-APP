import 'dart:ui';

import 'package:argos_app/features/reservations/data/dpi_parser.dart';
import 'package:flutter_test/flutter_test.dart';

ScannedLine _l(String text, double x, double y, {double w = 200, double h = 24}) =>
    ScannedLine(text, Rect.fromLTWH(x, y, w, h));

/// Frente con la disposición del DPI. Datos inventados.
List<ScannedLine> _front({String cui = '1234 56789 0101', List<ScannedLine>? names}) => [
  _l('REPÚBLICA DE GUATEMALA', 300, 20, w: 400),
  _l('REGISTRO NACIONAL DE LAS PERSONAS', 300, 50, w: 420),
  _l('DOCUMENTO PERSONAL DE IDENTIFICACIÓN', 300, 80, w: 430),
  _l('CUI', 40, 130, w: 50),
  _l(cui, 40, 160, w: 260),
  ...names ??
      [
        _l('NOMBRE / GIVEN NAME', 400, 130, w: 180, h: 16),
        _l('ANA LUCÍA', 400, 150),
        _l('DEL ROSARIO', 400, 178),
        _l('APELLIDO / SURNAME', 400, 220, w: 180, h: 16),
        _l('PÉREZ', 400, 240),
        _l('DE LEÓN', 400, 268),
      ],
  _l('NACIONALIDAD / NATIONALITY', 400, 310, w: 220, h: 16),
  _l('GTM', 400, 330, w: 60),
  _l('SEXO', 640, 310, w: 60, h: 16),
  _l('FEMENINO', 640, 330, w: 110),
  _l('FECHA DE NACIMIENTO', 400, 370, w: 200, h: 16),
  _l('01ENE1990', 400, 390, w: 130),
  _l('22/12/2026 09:42 | LAU-01', 700, 900, w: 300),
];

void main() {
  test('verificador del CUI', () {
    expect(isValidCui('1234567890101'), isTrue);
    expect(isValidCui('1234567880101'), isFalse); // dígito verificador
    expect(isValidCui('1234567892301'), isFalse); // no hay departamento 23
    expect(isValidCui('123456789010'), isFalse);
  });

  test('frente: número y nombre en dos líneas cada uno', () {
    final d = parseDpi(_front()..shuffle());
    expect(d.number, '1234567890101');
    expect(d.numberVerified, isTrue);
    expect(d.fullName, 'Ana Lucía del Rosario Pérez de León');
  });

  test('etiquetas en español e inglés en líneas aparte, y valor en la misma línea', () {
    final stacked = parseDpi(
      _front(
        names: [
          _l('NOMBRE', 400, 130, w: 80, h: 14),
          _l('GIVEN NAME', 400, 145, w: 90, h: 14),
          _l('JUAN', 400, 162),
          _l('APELLIDO', 400, 220, w: 90, h: 14),
          _l('SURNAME', 400, 235, w: 80, h: 14),
          _l('GARCÍA LÓPEZ', 400, 252),
          _l('APELLIDO DE CASADA', 400, 285, w: 150, h: 14),
        ],
      ),
    );
    expect(stacked.fullName, 'Juan García López');

    final inline = parseDpi(
      _front(names: [_l('Nombre: JUAN JOSÉ', 400, 130), _l('Apellido: IXCOY TZOC', 400, 180)]),
    );
    expect(inline.fullName, 'Juan José Ixcoy Tzoc');
  });

  test('número leído en pedazos o con letras parecidas', () {
    final parts = [
      for (final l in _front())
        if (l.text != '1234 56789 0101') l,
      _l('56789', 130, 161, w: 80),
      _l('1234', 40, 160, w: 70),
      _l('0101', 230, 159, w: 70),
    ];
    expect(parseDpi(parts).number, '1234567890101');
    expect(parseDpi(_front(cui: 'I234 S6789 O1O1')).number, '1234567890101');
  });

  test('si el verificador no cuadra se entrega el número con aviso', () {
    final d = parseDpi(_front(cui: '1234 56784 0101'));
    expect(d.number, '1234567840101');
    expect(d.numberVerified, isFalse);
  });

  test('medio nombre no se entrega y una foto cualquiera no inventa datos', () {
    expect(parseDpi(_front(names: [_l('NOMBRE', 400, 130, h: 16), _l('ANA', 400, 150)])).fullName, isNull);
    expect(parseDpi([_l('Factura 4521', 0, 0), _l('Tel. 5555 1234', 0, 40)]).isEmpty, isTrue);
    expect(parseDpi(const []).isEmpty, isTrue);
  });

  test('reverso: zona de lectura mecánica', () {
    final d = parseDpi([
      _l('IDGTM123456789<0101<<<<<<<<<<<', 20, 400, w: 900),
      _l('9001011F3001017GTM<<<<<<<<<<<4', 20, 440, w: 900),
      _l('PEREZ<LOPEZ<<ANA<LUCIA<<<<<<<<', 20, 480, w: 900),
    ]);
    expect(d.number, '1234567890101');
    expect(d.fullName, 'Ana Lucia Perez Lopez');
  });
}
