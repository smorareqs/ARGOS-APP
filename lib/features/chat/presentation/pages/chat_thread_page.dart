import 'dart:io';

import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/chat/data/chat_repository.dart';
import 'package:argos_app/features/chat/models/chat.dart';
import 'package:argos_app/features/chat/presentation/widgets/chat_media.dart';
import 'package:argos_app/features/guest/presentation/providers/guest_session.dart';
import 'package:argos_app/features/hr/presentation/widgets/hr_widgets.dart';
import 'package:argos_app/features/tickets/presentation/widgets/draft_photos.dart';
import 'package:argos_app/features/uploads/data/repositories/upload_queue.dart';
import 'package:argos_app/features/uploads/models/pending_upload.dart';
import 'package:argos_app/features/uploads/presentation/providers/upload_providers.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// B23 · Conversación del personal: burbujas por día, fotos, cargar
/// anteriores al subir y escribir abajo. Archivada = solo lectura.
class ChatThreadPage extends ConsumerWidget {
  const ChatThreadPage({super.key, required this.id, this.now});

  final String id;
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conv = ref.watch(conversationProvider(id)).valueOrNull;
    final r = conv?.reservation;
    final overline = r != null
        ? '${r.propertyCode} · ${r.code}'
        : (conv?.isGroup ?? false)
        ? 'Grupo · ${conv!.participants.length} personas'
        : 'Chat';
    return HrPage(
      title: conv?.title.isNotEmpty == true ? conv!.title : 'Conversación',
      overline: overline,
      trailing: conv == null
          ? null
          : AppIconButton(
              icon: conv.muted ? CustomIcons.muted : CustomIcons.notifications,
              semanticLabel: conv.muted ? 'Activar avisos' : 'Silenciar',
              onPressed: () async {
                try {
                  await ref.read(chatRepositoryProvider).mute(id, !conv.muted);
                  ref.invalidate(conversationProvider(id));
                  if (context.mounted) {
                    showToast(context, conv.muted ? 'Avisos activados.' : 'Conversación silenciada.');
                  }
                } on Object catch (e) {
                  if (context.mounted) showToast(context, errorMessage(e));
                }
              },
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (r != null) _ReservationStrip(reservation: r),
          Expanded(
            child: _ThreadView(
              threadId: id,
              now: now,
              showSenders: conv == null || conv.isGroup || conv.isGuest,
              archived: conv?.isArchived ?? false,
              allowPhotos: true,
              archivedText: 'Conversación archivada. Ya no se puede escribir.',
            ),
          ),
        ],
      ),
    );
  }
}

/// F8 · Chat del huésped con la empresa (solo texto).
class GuestChatPage extends ConsumerWidget {
  const GuestChatPage({super.key, this.now});

  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = guestMeOf(ref.watch(guestSessionProvider));
    final info = ref.watch(guestChatInfoProvider).valueOrNull;
    return HrPage(
      title: me?.tenantName.isNotEmpty == true ? me!.tenantName : 'Anfitrión',
      overline: 'Chat de tu estancia',
      body: _ThreadView(
        threadId: guestThread,
        now: now,
        showSenders: true,
        archived: info?.isArchived ?? false,
        allowPhotos: false,
        archivedText: 'Tu estancia terminó. Para algo más, escribe a la empresa por correo.',
        emptyText: 'Escribe aquí si necesitas algo durante tu estancia. Te responde el equipo.',
      ),
    );
  }
}

class _ReservationStrip extends StatelessWidget {
  const _ReservationStrip({required this.reservation});

  final ChatReservation reservation;

  @override
  Widget build(BuildContext context) {
    String d(DateTime x) => '${x.day}/${x.month}';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: CustomColors.surface,
        borderRadius: BorderRadius.circular(CustomDimensions.radiusCard),
        border: Border.all(color: CustomColors.border),
      ),
      child: Row(
        children: [
          Icon(CustomIcons.property, size: 18, color: CustomColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${reservation.guestName} · ${reservation.propertyName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CustomTypography.bodySmall.copyWith(color: CustomColors.textPrimary),
            ),
          ),
          const SizedBox(width: 8),
          Text('${d(reservation.checkIn)} – ${d(reservation.checkOut)}', style: CustomTypography.label),
        ],
      ),
    );
  }
}

class _ThreadView extends ConsumerStatefulWidget {
  const _ThreadView({
    required this.threadId,
    required this.showSenders,
    required this.archived,
    required this.allowPhotos,
    required this.archivedText,
    this.emptyText = 'Aún no hay mensajes. Escribe el primero.',
    this.now,
  });

  final String threadId;
  final bool showSenders;
  final bool archived;
  final bool allowPhotos;
  final String archivedText;
  final String emptyText;
  final DateTime? now;

  @override
  ConsumerState<_ThreadView> createState() => _ThreadViewState();
}

class _ThreadViewState extends ConsumerState<_ThreadView> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  late final _photo = DraftPhotos('chat-${widget.threadId}', entity: 'chat');
  late final UploadQueue _queue;

  @override
  void initState() {
    super.initState();
    _queue = ref.read(uploadQueueProvider);
    _text.addListener(() => setState(() {}));
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) {
        ref.read(chatThreadProvider(widget.threadId).notifier).loadOlder();
      }
    });
  }

  @override
  void dispose() {
    if (widget.allowPhotos) _photo.discard(_queue);
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _attach(int taken) async {
    final source = await pickChatMediaSource(context);
    if (source == null || !mounted) return;
    final left = chatMaxAttachments - taken;
    final entity = (_photo.entityType, _photo.entityId);
    try {
      switch (source) {
        case ChatMediaSource.camera:
          await _photo.take(context, ref, module: 'chat', kind: 'image', title: 'Fotos para el chat', maxPhotos: left);
        case ChatMediaSource.video:
          final v = await ImagePicker().pickVideo(source: ImageSource.camera, maxDuration: chatMaxVideoLength);
          if (v != null) await _enqueueVideo(v.path);
        case ChatMediaSource.gallery:
          final picked = await ImagePicker().pickMultipleMedia(limit: left > 1 ? left : null);
          for (final f in picked.take(left)) {
            if (isVideoPath(f.path)) {
              await _enqueueVideo(f.path);
            } else {
              final bytes = await shrinkGalleryPhoto(await f.readAsBytes());
              await _queue.enqueue(bytes: bytes, module: 'chat', kind: 'image', entityType: entity.$1, entityId: entity.$2);
            }
          }
      }
    } catch (e) {
      if (mounted) showToast(context, 'No se pudo adjuntar: $e');
    }
  }

  Future<void> _enqueueVideo(String path) async {
    if (await File(path).length() > chatMaxVideoBytes) {
      if (mounted) showToast(context, 'El video pesa más de 100 MB. Graba uno más corto.');
      return;
    }
    await _queue.enqueueFile(
      path: path,
      module: 'chat',
      kind: 'video',
      entityType: _photo.entityType,
      entityId: _photo.entityId,
      contentType: videoContentType(path),
    );
  }

  Future<void> _send(List<PendingUpload> photos) async {
    final body = _text.text.trim();
    final ids = DraftPhotos.fileIds(photos);
    if (body.isEmpty && ids.isEmpty) return;
    _text.clear();
    final previews = [
      for (final p in photos)
        ChatAttachment(fileId: p.fileId ?? '', kind: isVideoPath(p.localPath) ? 'video' : 'image', url: p.localPath),
    ];
    final ok = await ref
        .read(chatThreadProvider(widget.threadId).notifier)
        .send(body: body, fileIds: ids, previews: previews);
    if (ok) {
      for (final p in photos) {
        await _queue.remove(p.id);
      }
    }
    if (!ok && mounted) showToast(context, 'No se pudo enviar. Toca el mensaje para reintentar.');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatThreadProvider(widget.threadId));
    final ctrl = ref.read(chatThreadProvider(widget.threadId).notifier);
    final photos = widget.allowPhotos ? _photo.of(ref) : const <PendingUpload>[];
    final now = widget.now ?? DateTime.now();
    final photoReady = photos.isNotEmpty && DraftPhotos.allUploaded(photos);
    final canSend = _text.text.trim().isNotEmpty ? (photos.isEmpty || photoReady) : photoReady;

    Widget list;
    if (state.messages.isEmpty && state.loading) {
      list = Center(child: CircularProgressIndicator(color: CustomColors.primary));
    } else if (state.messages.isEmpty && state.error != null) {
      list = hrError(state.error, ctrl.refresh);
    } else if (state.messages.isEmpty) {
      list = ListView(
        padding: const EdgeInsets.all(16),
        children: [EmptyState(icon: CustomIcons.forum, title: 'Sin mensajes', message: widget.emptyText)],
      );
    } else {
      final items = _buildItems(state.messages, now);
      list = ListView.builder(
        controller: _scroll,
        reverse: true,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        itemCount: items.length + (state.loadingOlder ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == items.length) {
            return const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            );
          }
          return items[i];
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: list),
        ChatComposer(
          controller: _text,
          enabled: !widget.archived,
          disabledText: widget.archivedText,
          canSend: canSend,
          hintText: widget.allowPhotos ? 'Escribe un mensaje' : 'Escribe tu mensaje',
          onSend: () => _send(photos),
          onCamera: !widget.allowPhotos || photos.length >= chatMaxAttachments ? null : () => _attach(photos.length),
          attachment: photos.isEmpty ? null : _Attachments(uploads: photos, queue: _queue),
        ),
      ],
    );
  }

  /// Lista invertida (lo más nuevo primero) con un separador por día.
  List<Widget> _buildItems(List<ChatMessage> messages, DateTime now) {
    final out = <Widget>[];
    for (var i = messages.length - 1; i >= 0; i--) {
      final m = messages[i];
      final prev = i > 0 ? messages[i - 1] : null;
      final sameDay =
          prev != null &&
          prev.createdAt.year == m.createdAt.year &&
          prev.createdAt.month == m.createdAt.month &&
          prev.createdAt.day == m.createdAt.day;
      final grouped =
          sameDay &&
          !prev.isSystem &&
          !m.isSystem &&
          prev.mine == m.mine &&
          prev.senderId == m.senderId &&
          m.createdAt.difference(prev.createdAt).inMinutes < 5;
      final media = m.attachments;
      final single = media.length == 1 && !media.first.isVideo ? chatImage(media.first.url) : null;
      final grid = media.length > 1 || (media.length == 1 && media.first.isVideo);
      out.add(
        ChatBubble(
          key: ValueKey(m.id),
          mine: m.mine,
          time: chatTime(m.createdAt),
          body: m.body,
          sender: widget.showSenders && !m.mine && !grouped && m.senderName.isNotEmpty ? m.senderName : null,
          image: single,
          media: grid ? ChatMediaGrid(items: media, onOpen: (i) => openChatMedia(context, media, i)) : null,
          system: m.isSystem,
          grouped: grouped,
          state: switch (m.state) {
            MessageState.sent => ChatSendState.sent,
            MessageState.sending => ChatSendState.sending,
            MessageState.failed => ChatSendState.failed,
          },
          onRetry: m.state == MessageState.failed
              ? () => ref.read(chatThreadProvider(widget.threadId).notifier).retry(m)
              : null,
          onOpenImage: single == null ? null : () => openChatMedia(context, media, 0),
        ),
      );
      if (!sameDay) out.add(ChatDayDivider(label: chatDayLabel(m.createdAt, now)));
    }
    return out;
  }
}

/// Lo que se va a mandar, con su estado de subida y para quitarlo.
class _Attachments extends StatelessWidget {
  const _Attachments({required this.uploads, required this.queue});

  final List<PendingUpload> uploads;
  final UploadQueue queue;

  @override
  Widget build(BuildContext context) {
    final failed = uploads.where((u) => u.status == UploadStatus.error).toList();
    final pending = uploads.where((u) => u.status != UploadStatus.done).length;
    final videos = uploads.where((u) => isVideoPath(u.localPath)).length;
    final photos = uploads.length - videos;
    final what = [
      if (photos > 0) photos == 1 ? '1 foto' : '$photos fotos',
      if (videos > 0) videos == 1 ? '1 video' : '$videos videos',
    ].join(' y ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: uploads.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final u = uploads[i];
              final video = isVideoPath(u.localPath);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  if (video)
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(10)),
                      alignment: Alignment.center,
                      child: u.status == UploadStatus.done
                          ? const Icon(CustomIcons.play, color: Colors.white)
                          : u.status == UploadStatus.error
                          ? IconButton(
                              tooltip: 'Reintentar',
                              onPressed: () => queue.retry(u.id),
                              icon: Icon(CustomIcons.retry, color: CustomColors.error),
                            )
                          : SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, value: u.progress, color: Colors.white),
                            ),
                    )
                  else
                    PhotoThumb(
                      image: FileImage(File(u.localPath)),
                      size: 64,
                      status: switch (u.status) {
                        UploadStatus.queued => PhotoUploadStatus.queued,
                        UploadStatus.uploading => PhotoUploadStatus.uploading,
                        UploadStatus.done => PhotoUploadStatus.done,
                        UploadStatus.error => PhotoUploadStatus.error,
                      },
                      progress: u.progress,
                      onRetry: () => queue.retry(u.id),
                    ),
                  Positioned(
                    top: -6,
                    right: -6,
                    child: Semantics(
                      button: true,
                      label: video ? 'Quitar video' : 'Quitar foto',
                      child: GestureDetector(
                        onTap: () => queue.remove(u.id),
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(color: CustomColors.textPrimary, shape: BoxShape.circle),
                          child: const Icon(CustomIcons.close, size: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        Text(
          failed.isNotEmpty
              ? failed.first.lastError ?? 'No se pudo subir. Toca para reintentar.'
              : pending > 0
              ? 'Subiendo $what…'
              : '${what[0].toUpperCase()}${what.substring(1)} para enviar',
          style: CustomTypography.bodySmall,
        ),
      ],
    );
  }
}
