import 'dart:io';

import 'package:argos_app/features/hr/models/hr.dart';
import 'package:argos_app/features/tasks/presentation/widgets/task_photos.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Selfies de entrada y salida de un marcaje. Si la sesión no puede verlas
/// (el backend responde 404) no se muestra nada.
class PunchSelfies extends StatelessWidget {
  const PunchSelfies({super.key, required this.record, this.size = 44});

  final AttendanceRecord record;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shots = [
      if (record.inPhotoFileId != null) ('Entrada', record.inPhotoFileId!),
      if (record.outPhotoFileId != null) ('Salida', record.outPhotoFileId!),
    ];
    if (shots.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final (label, id) in shots) _Selfie(label: label, fileId: id, size: size)],
    );
  }
}

class _Selfie extends ConsumerWidget {
  const _Selfie({required this.label, required this.fileId, required this.size});

  final String label;
  final String fileId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(fileUrlProvider(fileId)).valueOrNull;
    if (url == null) return const SizedBox.shrink();
    final image = _image(url);
    return Semantics(
      button: true,
      label: 'Foto de $label',
      child: GestureDetector(
        onTap: () => _open(context, image, label),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(CustomDimensions.radiusSm),
              child: Image(
                image: image,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: CustomTypography.bodySmall.copyWith(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

ImageProvider _image(String url) =>
    url.startsWith('/') || url.startsWith('file:') ? FileImage(File(url.replaceFirst('file://', ''))) : NetworkImage(url);

void _open(BuildContext context, ImageProvider image, String label) => showDialog<void>(
  context: context,
  barrierColor: Colors.black87,
  builder: (dialogContext) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: Stack(
      children: [
        Positioned.fill(child: InteractiveViewer(child: Image(image: image, fit: BoxFit.contain))),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: SafeArea(
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Cerrar',
                  color: Colors.white,
                  icon: const Icon(CustomIcons.close),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
                const SizedBox(width: 4),
                Text('Foto de $label', style: CustomTypography.body.copyWith(color: Colors.white)),
              ],
            ),
          ),
        ),
      ],
    ),
  ),
);
