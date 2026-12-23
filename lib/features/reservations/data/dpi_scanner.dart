import 'dart:io';
import 'dart:typed_data';

import 'package:argos_app/features/camera/presentation/pages/camera_page.dart';
import 'package:argos_app/features/reservations/data/dpi_parser.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

final dpiScannerProvider = Provider<DpiScanner>((_) => const DpiScanner());

/// Toma la foto del DPI y lee sus datos dentro del teléfono: la foto no se
/// manda a ningún servicio para leerla y funciona sin internet.
class DpiScanner {
  const DpiScanner();

  /// La foto ya comprimida, o null si se cerró la cámara sin tomarla.
  Future<Uint8List?> takePhoto(BuildContext context, {String? propertyCode}) async {
    final shots = await openCamera(
      context,
      CameraRequest(title: 'Frente del DPI', propertyCode: propertyCode, maxPhotos: 1, documentGuide: true),
    );
    return shots?.firstOrNull;
  }

  Future<DpiData> read(Uint8List photo) async {
    // El lector pide un archivo: es temporal y se borra al terminar.
    final file = File(p.join((await getTemporaryDirectory()).path, '${const Uuid().v4()}.jpg'));
    final recognizer = TextRecognizer();
    try {
      await file.writeAsBytes(photo, flush: true);
      final text = await recognizer.processImage(InputImage.fromFilePath(file.path));
      return parseDpi([
        for (final block in text.blocks)
          for (final line in block.lines) ScannedLine(line.text, line.boundingBox),
      ]);
    } finally {
      await recognizer.close();
      if (file.existsSync()) await file.delete();
    }
  }
}
