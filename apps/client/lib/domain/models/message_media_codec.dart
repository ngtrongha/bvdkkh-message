import 'dart:convert';

import 'message.dart';

/// Shared wire codec between server `kind` + `body` strings and strongly typed [MessageBody].
/// Media messages (`image`, `file`, `voice`) carry a JSON object inside `body` with
/// `attachment_id`, `file_name`, `mime_type`, `size_bytes`, `sha256`, and `duration_seconds`.
abstract final class MessageMediaCodec {
  static String encodeMediaPayload({
    String? attachmentId,
    required String fileName,
    required String mimeType,
    required int sizeBytes,
    String? sha256,
    int durationSeconds = 0,
  }) {
    return jsonEncode({
      if (attachmentId != null && attachmentId.isNotEmpty)
        'attachment_id': attachmentId,
      'file_name': fileName,
      'mime_type': mimeType,
      'size_bytes': sizeBytes,
      if (sha256 != null && sha256.isNotEmpty) 'sha256': sha256,
      if (durationSeconds > 0) 'duration_seconds': durationSeconds,
    });
  }

  static MessageBody decodeFromWire({
    required String kind,
    required String rawBody,
    required bool isUrgent,
    bool isRecalled = false,
  }) {
    if (isRecalled || kind == 'recalled') {
      return const MessageBody.recalled();
    }
    switch (kind) {
      case 'image':
        final map = _tryDecodeMap(rawBody);
        return MessageBody.image(
          fileName: (map?['file_name'] as String?) ?? 'hinh_anh.png',
          sizeBytes: (map?['size_bytes'] as num?)?.toInt() ?? 0,
          attachmentId: map?['attachment_id'] as String?,
          mimeType: map?['mime_type'] as String? ?? 'image/png',
          sha256: map?['sha256'] as String?,
        );
      case 'file':
        final map = _tryDecodeMap(rawBody);
        return MessageBody.file(
          fileName: (map?['file_name'] as String?) ?? 'tep_dinh_kem',
          mimeType: (map?['mime_type'] as String?) ?? 'application/octet-stream',
          sizeBytes: (map?['size_bytes'] as num?)?.toInt() ?? 0,
          attachmentId: map?['attachment_id'] as String?,
          sha256: map?['sha256'] as String?,
        );
      case 'voice':
        final map = _tryDecodeMap(rawBody);
        return MessageBody.voice(
          durationSeconds: (map?['duration_seconds'] as num?)?.toInt() ?? 0,
          fileName: (map?['file_name'] as String?) ?? 'ghi_am.wav',
          mimeType: (map?['mime_type'] as String?) ?? 'audio/wav',
          sizeBytes: (map?['size_bytes'] as num?)?.toInt(),
          attachmentId: map?['attachment_id'] as String?,
          sha256: map?['sha256'] as String?,
        );
      default:
        return isUrgent
            ? MessageBody.urgentAlert(text: rawBody)
            : MessageBody.text(text: rawBody);
    }
  }

  static String kindOfBody(MessageBody body) => switch (body) {
    TextMessageBody() => 'text',
    UrgentAlertMessageBody() => 'urgent_alert',
    ImageMessageBody() => 'image',
    FileMessageBody() => 'file',
    VoiceMessageBody() => 'voice',
    RecalledMessageBody() => 'recalled',
  };

  static String previewTextForBody(MessageBody body, {bool isUrgent = false}) =>
      switch (body) {
        TextMessageBody(:final text) => isUrgent ? '[KHẨN] $text' : text,
        UrgentAlertMessageBody(:final text) => '[KHẨN] $text',
        ImageMessageBody(:final fileName) => '[Hình ảnh] $fileName',
        FileMessageBody(:final fileName) => '[Tệp] $fileName',
        VoiceMessageBody(:final durationSeconds) =>
          '[Tin nhắn thoại] ${formatDuration(durationSeconds)}',
        RecalledMessageBody() => 'Tin nhắn đã thu hồi',
      };

  static String searchTextForBody(MessageBody body) => switch (body) {
    TextMessageBody(:final text) => text,
    UrgentAlertMessageBody(:final text) => text,
    ImageMessageBody(:final fileName) => fileName,
    FileMessageBody(:final fileName) => fileName,
    VoiceMessageBody(:final fileName) => fileName ?? 'tin nhan thoai',
    RecalledMessageBody() => '',
  };

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    final gb = bytes / (1024 * 1024 * 1024);
    return gb == gb.roundToDouble()
        ? '${gb.toStringAsFixed(0)} GB'
        : '${gb.toStringAsFixed(2)} GB';
  }

  static String formatDuration(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final mm = (safe ~/ 60).toString().padLeft(2, '0');
    final ss = (safe % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  static String mimeFromExtension(String filename) {
    final dot = filename.lastIndexOf('.');
    final ext = dot >= 0 ? filename.substring(dot + 1).toLowerCase() : '';
    return switch (ext) {
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'pdf' => 'application/pdf',
      'docx' =>
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'doc' => 'application/msword',
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'xls' => 'application/vnd.ms-excel',
      'pptx' =>
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'ppt' => 'application/vnd.ms-powerpoint',
      'zip' => 'application/zip',
      'rar' => 'application/vnd.rar',
      '7z' => 'application/x-7z-compressed',
      'mp4' => 'video/mp4',
      'mp3' => 'audio/mpeg',
      'm4a' || 'aac' => 'audio/mp4',
      'ogg' => 'audio/ogg',
      'wav' => 'audio/wav',
      'txt' => 'text/plain',
      'csv' => 'text/csv',
      'dcm' => 'application/dicom',
      _ => 'application/octet-stream',
    };
  }

  static Map<String, dynamic>? _tryDecodeMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
