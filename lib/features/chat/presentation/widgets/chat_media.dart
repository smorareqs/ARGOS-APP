import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:argos_app/core/media/photo_processor.dart' show photoJpegQuality, photoMaxSide;
import 'package:argos_app/features/chat/models/chat.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:url_launcher/url_launcher.dart';

/// Máximo de adjuntos por mensaje (fase07 §4.6).
const chatMaxAttachments = 10;

/// Tamaño máximo de un video del chat (chat/video: 100 MB).
const chatMaxVideoBytes = 100 * 1024 * 1024;

/// Duración máxima al grabar un video desde el chat.
const chatMaxVideoLength = Duration(seconds: 60);

bool isVideoPath(String path) {
  final p = path.toLowerCase();
  return p.endsWith('.mp4') || p.endsWith('.mov') || p.endsWith('.webm') || p.endsWith('.3gp');
}

String videoContentType(String path) {
  final p = path.toLowerCase();
  if (p.endsWith('.mov')) return 'video/quicktime';
  if (p.endsWith('.webm')) return 'video/webm';
  return 'video/mp4';
}

/// Foto de la galería lista para subir: orientación, lado mayor de
/// [photoMaxSide] px y JPEG [photoJpegQuality] (sin marca de agua: no es
/// evidencia). Corre en otro isolate.
Future<Uint8List> shrinkGalleryPhoto(Uint8List original) => Isolate.run(() {
  final decoded = img.decodeImage(original);
  if (decoded == null) return original;
  var image = img.bakeOrientation(decoded);
  final side = math.max(image.width, image.height);
  if (side > photoMaxSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: photoMaxSide)
        : img.copyResize(image, height: photoMaxSide);
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: photoJpegQuality));
});

ImageProvider? chatImage(String url) {
  if (url.isEmpty) return null;
  if (url.startsWith('/') || url.startsWith('file:') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(url)) {
    return FileImage(File(url.replaceFirst('file://', '')));
  }
  return NetworkImage(url);
}

/// Fotos y videos de un mensaje: uno grande, o una rejilla de dos columnas.
class ChatMediaGrid extends StatelessWidget {
  const ChatMediaGrid({super.key, required this.items, required this.onOpen});

  final List<ChatAttachment> items;
  final void Function(int index) onOpen;

  @override
  Widget build(BuildContext context) {
    if (items.length == 1) return _tile(0, 220, 220);
    return SizedBox(
      width: 220,
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [for (var i = 0; i < items.length; i++) _tile(i, 108, 108)],
      ),
    );
  }

  Widget _tile(int i, double w, double h) {
    final a = items[i];
    final image = a.isVideo ? null : chatImage(a.url);
    return Semantics(
      button: true,
      label: a.isVideo ? 'Ver video' : 'Ver foto',
      child: GestureDetector(
        onTap: () => onOpen(i),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(items.length == 1 ? 15 : 10),
          child: SizedBox(
            width: w,
            height: h,
            child: image != null
                ? Image(
                    image: image,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _placeholder(CustomIcons.photo),
                  )
                : _video(),
          ),
        ),
      ),
    );
  }

  Widget _placeholder(IconData icon) => Container(
    color: CustomColors.track,
    alignment: Alignment.center,
    child: Icon(icon, color: CustomColors.textMuted),
  );

  Widget _video() => Container(
    color: Colors.black87,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
          child: const Icon(CustomIcons.play, color: Colors.white, size: 28),
        ),
        const SizedBox(height: 6),
        Text('Video', style: CustomTypography.verdana(fontSize: 12, color: Colors.white)),
      ],
    ),
  );
}

/// Abre un adjunto: las fotos en un visor que se desliza; el video en el
/// reproductor del teléfono.
Future<void> openChatMedia(BuildContext context, List<ChatAttachment> items, int start) async {
  final a = items[start];
  if (a.isVideo) {
    final uri = a.url.startsWith('http') ? Uri.parse(a.url) : Uri.file(a.url.replaceFirst('file://', ''));
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo abrir el video.')));
    }
    return;
  }
  final photos = [for (final x in items) if (!x.isVideo) x];
  final initial = photos.indexOf(a);
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (dialogContext) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: PageView(
              controller: PageController(initialPage: math.max(0, initial)),
              children: [
                for (final p in photos)
                  InteractiveViewer(
                    child: Image(image: chatImage(p.url)!, fit: BoxFit.contain),
                  ),
              ],
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            child: SafeArea(
              child: IconButton(
                tooltip: 'Cerrar',
                color: Colors.white,
                icon: const Icon(CustomIcons.close),
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Qué adjuntar desde el chat.
enum ChatMediaSource { camera, video, gallery }

Future<ChatMediaSource?> pickChatMediaSource(BuildContext context) => showArgosSheet<ChatMediaSource>(
  context,
  builder: (context) => SheetScaffold(
    title: 'Adjuntar',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: Icon(CustomIcons.camera, color: CustomColors.primary),
          title: const Text('Tomar fotos'),
          onTap: () => Navigator.of(context).pop(ChatMediaSource.camera),
        ),
        ListTile(
          leading: Icon(Icons.videocam_outlined, color: CustomColors.primary),
          title: const Text('Grabar video'),
          subtitle: const Text('Hasta 1 minuto'),
          onTap: () => Navigator.of(context).pop(ChatMediaSource.video),
        ),
        ListTile(
          leading: Icon(Icons.photo_library_outlined, color: CustomColors.primary),
          title: const Text('Elegir de la galería'),
          subtitle: const Text('Fotos y videos'),
          onTap: () => Navigator.of(context).pop(ChatMediaSource.gallery),
        ),
      ],
    ),
  ),
);
