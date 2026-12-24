import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/models/message.dart';
import '../../../domain/models/message_media_codec.dart';
import '../../documents/presentation/document_dialogs.dart';
import '../../documents/providers/documents_providers.dart';
import '../providers/media_providers.dart';

Future<void> showChatImagePreviewDialog({
  required BuildContext context,
  required WidgetRef ref,
  required Uint8List bytes,
  required String fileName,
  String? attachmentId,
  String? localPath,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: AppTheme.railNavy,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      fileName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final picked = await showFolderPickerDialog(
                        context: ctx,
                        title: 'Lưu ảnh vào Tài liệu của tôi',
                        confirmLabel: 'Lưu vào đây',
                        showQuotaBanner: true,
                      );
                      if (picked == null || !ctx.mounted) return;
                      final attId = attachmentId;
                      final res = await ref
                          .read(documentsProvider.notifier)
                          .saveFromAttachment(
                            attachmentId: attId ?? 'local-$fileName',
                            folderId: picked.folderId,
                            filename: fileName,
                            mimeType: MessageMediaCodec.mimeFromExtension(
                              fileName,
                            ),
                            sizeBytes: bytes.length,
                            fallbackBytes: bytes,
                          );
                      if (!ctx.mounted) return;
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(
                          content: Text(
                            res.error ??
                                'Đã lưu "${res.document?.name ?? fileName}" vào Tài liệu của tôi.',
                          ),
                          backgroundColor:
                              res.error != null ? AppTheme.crimsonUrgent : null,
                        ),
                      );
                    },
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    icon: const Icon(
                      Icons.create_new_folder_outlined,
                      size: 16,
                    ),
                    label: const Text('Lưu vào Tài liệu'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final saved = await ref
                          .read(mediaCacheProvider.notifier)
                          .saveAttachmentToDisk(
                            suggestedName: fileName,
                            attachmentId: attachmentId,
                            localPath: localPath,
                          );
                      if (!ctx.mounted) return;
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(
                          content: Text(
                            saved != null
                                ? 'Đã lưu ảnh: $saved'
                                : 'Chưa lưu ảnh.',
                          ),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    icon: const Icon(Icons.download_outlined, size: 16),
                    label: const Text('Lưu ảnh'),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    color: Colors.white,
                    icon: const Icon(Icons.close_outlined, size: 18),
                  ),
                ],
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ChatImageBubbleContent extends HookConsumerWidget {
  const ChatImageBubbleContent({
    super.key,
    required this.body,
    required this.isMine,
  });

  final ImageMessageBody body;
  final bool isMine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final mediaCache = ref.watch(mediaCacheProvider);
    final localBytes = useState<Uint8List?>(null);

    useEffect(() {
      var active = true;
      final path = body.localPath;
      if (path != null) {
        final f = File(path);
        if (f.existsSync()) {
          f.readAsBytes().then((b) {
            if (active) localBytes.value = b;
          });
          return () => active = false;
        }
      }
      if (body.attachmentId != null &&
          !mediaCache.containsKey(body.attachmentId)) {
        Future.microtask(
          () => ref
              .read(mediaCacheProvider.notifier)
              .ensureLoaded(body.attachmentId!),
        );
      }
      return () => active = false;
    }, [body.localPath, body.attachmentId]);

    final bytes = localBytes.value ??
        (body.attachmentId != null ? mediaCache[body.attachmentId!] : null);

    void openPreview() {
      if (bytes == null) return;
      showChatImagePreviewDialog(
        context: context,
        ref: ref,
        bytes: bytes,
        fileName: body.fileName,
        attachmentId: body.attachmentId,
        localPath: body.localPath,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: bytes != null ? openPreview : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: bytes != null
                ? Image.memory(
                    bytes,
                    width: 280,
                    height: 200,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  )
                : Container(
                    width: 240,
                    height: 120,
                    color: isMine
                        ? Colors.white.withValues(alpha: 0.12)
                        : p.surfaceSubtle,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.image_outlined,
                          size: 24,
                          color: isMine ? Colors.white : p.inkMuted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          body.attachmentId != null
                              ? 'Đang tải hình ảnh...'
                              : body.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: isMine ? Colors.white : p.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${body.fileName} • ${MessageMediaCodec.formatBytes(body.sizeBytes)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.tabular(
            TextStyle(
              fontSize: 11,
              color: isMine ? p.outgoingBubbleMeta : p.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class ChatFileBubbleContent extends ConsumerWidget {
  const ChatFileBubbleContent({
    super.key,
    required this.body,
    required this.isMine,
  });

  final FileMessageBody body;
  final bool isMine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final fg = isMine ? Colors.white : p.inkPrimary;
    final sub = isMine ? p.outgoingBubbleMeta : p.inkSecondary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isMine
                ? Colors.white.withValues(alpha: 0.16)
                : p.primarySoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            body.fileName.toLowerCase().endsWith('.pdf')
                ? Icons.picture_as_pdf_outlined
                : Icons.insert_drive_file_outlined,
            size: 18,
            color: isMine ? Colors.white : p.primary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                body.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                MessageMediaCodec.formatBytes(body.sizeBytes),
                style: AppTheme.tabular(TextStyle(fontSize: 11, color: sub)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Lưu vào Tài liệu của tôi',
          onPressed: () async {
            final picked = await showFolderPickerDialog(
              context: context,
              title: 'Lưu "${body.fileName}" vào Tài liệu của tôi',
              confirmLabel: 'Lưu vào đây',
              showQuotaBanner: true,
            );
            if (picked == null || !context.mounted) return;
            Uint8List? fallbackBytes;
            if (body.localPath != null && await File(body.localPath!).exists()) {
              fallbackBytes = await File(body.localPath!).readAsBytes();
            }
            if (!context.mounted) return;
            final res = await ref
                .read(documentsProvider.notifier)
                .saveFromAttachment(
                  attachmentId: body.attachmentId ?? 'local-${body.fileName}',
                  folderId: picked.folderId,
                  filename: body.fileName,
                  mimeType: body.mimeType,
                  sizeBytes: body.sizeBytes,
                  fallbackBytes: fallbackBytes,
                );
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  res.error ??
                      'Đã lưu "${res.document?.name ?? body.fileName}" vào Tài liệu của tôi.',
                ),
                backgroundColor:
                    res.error != null ? AppTheme.crimsonUrgent : null,
              ),
            );
          },
          color: fg,
          icon: const Icon(Icons.create_new_folder_outlined, size: 18),
        ),
        IconButton(
          tooltip: 'Tải xuống tệp',
          onPressed: () async {
            final saved = await ref
                .read(mediaCacheProvider.notifier)
                .saveAttachmentToDisk(
                  suggestedName: body.fileName,
                  attachmentId: body.attachmentId,
                  localPath: body.localPath,
                );
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  saved != null
                      ? 'Đã lưu tệp: $saved'
                      : 'Không thể tải xuống tệp đính kèm.',
                ),
              ),
            );
          },
          color: fg,
          icon: const Icon(Icons.download_outlined, size: 18),
        ),
      ],
    );
  }
}

class ChatVoiceBubbleContent extends HookConsumerWidget {
  const ChatVoiceBubbleContent({
    super.key,
    required this.body,
    required this.isMine,
  });

  final VoiceMessageBody body;
  final bool isMine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final player = useMemoized(AudioPlayer.new);
    final isPlaying = useState(false);
    final isLoading = useState(false);
    final position = useState(Duration.zero);
    final duration = useState(Duration(seconds: body.durationSeconds));

    useEffect(() {
      final s1 = player.onPlayerStateChanged.listen((st) {
        isPlaying.value = st == PlayerState.playing;
      });
      final s2 = player.onPositionChanged.listen((pos) {
        position.value = pos;
      });
      final s3 = player.onDurationChanged.listen((dur) {
        if (dur > Duration.zero) duration.value = dur;
      });
      final s4 = player.onPlayerComplete.listen((_) {
        isPlaying.value = false;
        position.value = Duration.zero;
      });
      return () {
        s1.cancel();
        s2.cancel();
        s3.cancel();
        s4.cancel();
        player.dispose();
      };
    }, [player]);

    Future<void> togglePlay() async {
      if (isPlaying.value) {
        await player.pause();
        return;
      }
      isLoading.value = true;
      try {
        String? path = body.localPath;
        if (path == null || !await File(path).exists()) {
          if (body.attachmentId != null) {
            path = await ref
                .read(mediaCacheProvider.notifier)
                .ensureTempFile(
                  body.attachmentId!,
                  body.fileName ?? 'voice.wav',
                );
          }
        }
        if (path == null) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Không tìm thấy dữ liệu âm thanh.'),
              ),
            );
          }
          return;
        }
        await player.play(DeviceFileSource(path));
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể phát tin nhắn thoại.')),
          );
        }
      } finally {
        if (context.mounted) isLoading.value = false;
      }
    }

    final fg = isMine ? Colors.white : p.inkPrimary;
    final trackBg = isMine
        ? Colors.white.withValues(alpha: 0.24)
        : p.border;
    final trackFg = isMine ? Colors.white : p.primary;
    final progress = duration.value.inMilliseconds > 0
        ? (position.value.inMilliseconds / duration.value.inMilliseconds)
            .clamp(0.0, 1.0)
        : 0.0;

    return SizedBox(
      width: 240,
      child: Row(
        children: [
          IconButton(
            onPressed: isLoading.value ? null : togglePlay,
            style: IconButton.styleFrom(
              backgroundColor: isMine
                  ? Colors.white.withValues(alpha: 0.16)
                  : p.primarySoft,
              foregroundColor: isMine ? Colors.white : p.primary,
              minimumSize: const Size(36, 36),
            ),
            icon: isLoading.value
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: isMine ? Colors.white : p.primary,
                    ),
                  )
                : Icon(
                    isPlaying.value
                        ? Icons.pause_outlined
                        : Icons.play_arrow_outlined,
                    size: 18,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: trackBg,
                    valueColor: AlwaysStoppedAnimation<Color>(trackFg),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${MessageMediaCodec.formatDuration(position.value.inSeconds)} / ${MessageMediaCodec.formatDuration(duration.value.inSeconds)}',
                  style: AppTheme.tabular(TextStyle(fontSize: 11, color: fg)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
