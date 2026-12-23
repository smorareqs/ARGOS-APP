import 'dart:math' as math;
import 'dart:ui';

/// Una línea de texto leída en la foto, con su lugar en la imagen.
class ScannedLine {
  const ScannedLine(this.text, this.box);

  final String text;
  final Rect box;
}

/// Lo que se pudo leer del DPI. Lo que no se leyó queda en null y se
/// escribe a mano.
class DpiData {
  const DpiData({this.number, this.numberVerified = false, this.fullName});

  /// CUI: 13 dígitos sin espacios.
  final String? number;

  /// El dígito verificador cuadra. Si es false, puede haber un dígito mal leído.
  final bool numberVerified;
  final String? fullName;

  bool get isEmpty => number == null && fullName == null;
}

/// CUI = 8 dígitos + verificador (módulo 11) + departamento + municipio.
bool isValidCui(String cui) {
  if (!RegExp(r'^\d{13}$').hasMatch(cui)) return false;
  final d = [for (final c in cui.codeUnits) c - 48];
  var sum = 0;
  for (var i = 0; i < 8; i++) {
    sum += d[i] * (i + 2);
  }
  final department = d[9] * 10 + d[10];
  final municipality = d[11] * 10 + d[12];
  // Sin tabla de municipios: se crean nuevos y un DPI real no debe fallar.
  return sum % 11 == d[8] && department >= 1 && department <= 22 && municipality >= 1 && municipality <= 40;
}

/// Saca el CUI y el nombre del texto del DPI. Lee el frente (por sus
/// etiquetas) y, si la foto fue del reverso, la zona de lectura mecánica.
DpiData parseDpi(List<ScannedLine> lines) {
  final sorted = [...lines]..sort((a, b) => a.box.top.compareTo(b.box.top));
  final mrz = [for (final l in sorted) ?_mrzLine(l.text)];

  final (number, verified) = _findNumber(sorted, mrz);
  final given = _valueOf(sorted, _Label.given);
  final surname = _valueOf(sorted, _Label.surname);
  // Con solo la mitad del nombre es mejor dejarlo vacío que guardarlo a medias.
  final name = given != null && surname != null ? '$given $surname' : _mrzName(mrz);

  return DpiData(number: number, numberVerified: verified, fullName: name == null ? null : _titleCase(name));
}

// ── Número ───────────────────────────────────────────────

(String?, bool) _findNumber(List<ScannedLine> lines, List<String> mrz) {
  final candidates = <String>[];
  // El número impreso va en grupos (0000 00000 0000) que a veces se leen como
  // líneas aparte: también se prueba cada renglón completo.
  final printed = [for (final l in lines) if (_mrzLine(l.text) == null) l];
  for (final text in [for (final l in printed) l.text, ..._rows(printed)]) {
    for (final m in RegExp(r'(?<![0-9A-Z])[0-9OQDILSBZ]{4}[ .-]*[0-9OQDILSBZ]{5}[ .-]*[0-9OQDILSBZ]{4}(?![0-9A-Z])').allMatches(text.toUpperCase())) {
      final raw = m[0]!;
      // Que sea casi todo números: "DOBLOZ…" no es un CUI.
      if (RegExp(r'\d').allMatches(raw).length < 9) continue;
      candidates.add(_digits(raw));
    }
  }
  final valid = candidates.where(isValidCui).firstOrNull ?? _mrzNumber(mrz);
  if (valid != null) return (valid, true);
  return (candidates.firstOrNull, false);
}

String _digits(String s) => s
    .replaceAll(RegExp('[OQD]'), '0')
    .replaceAll(RegExp('[IL]'), '1')
    .replaceAll('Z', '2')
    .replaceAll('S', '5')
    .replaceAll('B', '8')
    .replaceAll(RegExp(r'\D'), '');

/// Junta de izquierda a derecha las líneas que están a la misma altura.
List<String> _rows(List<ScannedLine> lines) {
  final rows = <List<ScannedLine>>[];
  for (final l in lines) {
    final row = rows.where((r) => (r.first.box.center.dy - l.box.center.dy).abs() < math.min(r.first.box.height, l.box.height) / 2).firstOrNull;
    row == null ? rows.add([l]) : row.add(l);
  }
  return [
    for (final r in rows)
      if (r.length > 1) (r..sort((a, b) => a.box.left.compareTo(b.box.left))).map((l) => l.text).join(' '),
  ];
}

// ── Nombre por etiquetas ─────────────────────────────────

enum _Label { given, surname, other }

final _given = RegExp(r'^(PRIMER |SEGUNDO )?(NOMBRES?|GIVEN NAMES?|FIRST NAMES?)\b');
final _surname = RegExp(r'^(PRIMER |SEGUNDO )?(APELLIDOS?|SURNAMES?|LAST NAMES?)\b');
final _other = RegExp(
  r'\b(CASADA|MARRIED|NACIONALIDAD|NATIONALITY|SEXO?|FECHA|DATE|NACIMIENTO|BIRTH|LUGAR|PLACE|PAIS|COUNTRY|CUI|'
  r'CODIGO|UNICO|REPUBLICA|GUATEMALA|CENTROAMERICA|REGISTRO|NACIONAL|PERSONAS|DOCUMENTO|PERSONAL|IDENTIFICACION|'
  r'IDENTIFICATION|IDENTITY|MASCULINO|FEMENINO|MALE|FEMALE|GTM|FIRMA|SIGNATURE|VENCIMIENTO|EXPIRY|EMISION)\b',
);
final _labelWords = RegExp(r'\b(PRIMER|SEGUNDO|NOMBRES?|APELLIDOS?|GIVEN|FIRST|LAST|SURNAMES?|NAMES?)\b');

_Label? _labelOf(String text) {
  final t = _plain(text);
  // "APELLIDO DE CASADA" no es el apellido.
  if (RegExp(r'\b(CASADA|MARRIED)\b').hasMatch(t)) return _Label.other;
  if (_given.hasMatch(t)) return _Label.given;
  if (_surname.hasMatch(t)) return _Label.surname;
  return _other.hasMatch(t) ? _Label.other : null;
}

String? _valueOf(List<ScannedLine> lines, _Label wanted) {
  for (final (i, label) in lines.indexed) {
    if (_labelOf(label.text) != wanted) continue;
    // "NOMBRE: ANA LUCÍA" en una sola línea.
    final inline = _nameIn(label.text);
    if (inline != null) return inline;

    // Si no, el valor está debajo, alineado con la etiqueta y en una o dos líneas.
    final found = <String>[];
    var last = label.box;
    for (final l in lines.skip(i + 1)) {
      if (l.box.center.dy <= label.box.bottom) continue;
      if (!_sameColumn(label.box, l.box)) continue;
      if (l.box.top - last.bottom > math.max(last.height, l.box.height) * 1.8) break;
      final kind = _labelOf(l.text);
      // "GIVEN NAME" debajo de "NOMBRE": la misma etiqueta en inglés.
      if (kind == wanted && found.isEmpty && _nameIn(l.text) == null) {
        last = l.box;
        continue;
      }
      final value = kind == null ? _nameIn(l.text) : null;
      if (value == null || found.length == 2) break;
      found.add(value);
      last = l.box;
    }
    if (found.isNotEmpty) return found.join(' ');
  }
  return null;
}

bool _sameColumn(Rect label, Rect value) =>
    value.left < label.right + label.width && (value.left - label.left).abs() < math.max(label.width, label.height * 6);

/// El nombre que hay en [text] sin las etiquetas, o null si no parece nombre.
String? _nameIn(String text) {
  // Las etiquetas se buscan sin tildes; [_plain] conserva el largo del texto.
  final plain = _plain(text);
  final out = StringBuffer();
  var from = 0;
  for (final m in _labelWords.allMatches(plain)) {
    out.write(text.substring(from, m.start));
    from = m.end;
  }
  out.write(text.substring(from));
  final value = out.toString().replaceAll(RegExp(r'[/:|.,]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return RegExp(r"^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ][A-Za-zÁÉÍÓÚÜÑáéíóúüñ' -]+$").hasMatch(value) ? value : null;
}

/// Mayúsculas sin tildes, letra por letra (mismo largo que el original).
String _plain(String s) {
  const from = 'ÁÉÍÓÚÜáéíóúü';
  const to = 'AEIOUUAEIOUU';
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final at = from.indexOf(s[i]);
    final c = at >= 0 ? to[at] : s[i].toUpperCase();
    out.write(c.length == 1 ? c : s[i]);
  }
  return out.toString();
}

// ── Reverso: zona de lectura mecánica (TD1, ICAO 9303) ───

/// La línea limpia si es de la zona mecánica: larga, sin minúsculas y con "<".
String? _mrzLine(String text) {
  final t = text.replaceAll(' ', '').replaceAll('«', '<<');
  return t.length >= 22 && t.contains('<<') && RegExp(r'^[A-Z0-9<]+$').hasMatch(t) ? t : null;
}

/// El CUI dentro de la primera línea. Solo se acepta si el verificador cuadra.
String? _mrzNumber(List<String> mrz) {
  for (final line in mrz) {
    if (!RegExp('^[I1][A-Z0-9<]GTM').hasMatch(line)) continue;
    final rest = line.substring(5);
    // Los números largos siguen después del verificador de la posición 15.
    final options = [rest, if (rest.length > 10) rest.substring(0, 9) + rest.substring(10)];
    for (final o in options) {
      final digits = o.replaceAll(RegExp(r'\D'), '');
      for (var i = 0; i + 13 <= digits.length; i++) {
        final cui = digits.substring(i, i + 13);
        if (isValidCui(cui)) return cui;
      }
    }
  }
  return null;
}

/// "PEREZ<LOPEZ<<ANA<LUCIA<<<" → "ANA LUCIA PEREZ LOPEZ".
String? _mrzName(List<String> mrz) {
  for (final line in mrz) {
    if (RegExp(r'\d').hasMatch(line) || line.startsWith('<')) continue;
    final parts = line.split('<<').where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) continue;
    return '${parts[1]} ${parts[0]}'.replaceAll('<', ' ').trim();
  }
  return null;
}

String _titleCase(String name) {
  const small = {'de', 'del', 'la', 'las', 'los', 'y'};
  final words = name.toLowerCase().split(RegExp(r'\s+'));
  return [
    for (final (i, w) in words.indexed)
      if (i > 0 && small.contains(w))
        w
      else
        w.split('-').map((p) => p.isEmpty ? p : p[0].toUpperCase() + p.substring(1)).join('-'),
  ].join(' ');
}
