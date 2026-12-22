import 'dart:io';

import 'package:flutter/widgets.dart';

/// Imagen de una foto ya subida: una ruta del teléfono (modo demo, donde la
/// foto se guarda localmente) o una URL firmada del servidor.
ImageProvider uploadedPhoto(String url) =>
    url.startsWith('/') || url.startsWith('file:') ? FileImage(File(url.replaceFirst('file://', ''))) : NetworkImage(url);
