import 'dart:io';

import 'package:argos_app/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // EB Garamond viene empaquetada en el design system: nunca se descarga.
  GoogleFonts.config.allowRuntimeFetching = false;
  await _forgetPreviousInstall();
  runApp(const ProviderScope(child: ArgosApp()));
}

/// En iOS el llavero sobrevive a desinstalar la app: sin esto, una instalación
/// nueva arrancaría con la sesión, el PIN y Face ID de la anterior. La marca
/// vive en los archivos de la app, que sí se borran al desinstalar.
Future<void> _forgetPreviousInstall() async {
  try {
    final marker = File('${(await getApplicationSupportDirectory()).path}/.installed');
    if (marker.existsSync()) return;
    await const FlutterSecureStorage().deleteAll();
    marker
      ..createSync(recursive: true)
      ..writeAsStringSync(DateTime.now().toIso8601String());
  } catch (_) {}
}
