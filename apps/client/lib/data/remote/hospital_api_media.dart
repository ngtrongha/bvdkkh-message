part of 'hospital_api_client.dart';

mixin _HospitalApiMediaMixin on _HospitalApiClientBase {
  Future<CallTokenPayload> requestCallToken({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String mediaType,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/calls/token',
      bearerToken: accessToken,
      body: {'conversation_id': conversationId, 'media_type': mediaType},
    );
    final rawIce = json['ice_servers'] as List<dynamic>? ?? const [];
    return CallTokenPayload(
      livekitUrl: json['livekit_url'] as String,
      roomName: json['room_name'] as String,
      token: json['token'] as String,
      iceServers: rawIce.whereType<Map<String, dynamic>>().toList(),
    );
  }

  Future<List<ServerCallHistoryItem>> fetchCallHistory({
    required String baseUrl,
    required String accessToken,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/calls/history',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map((m) {
      return ServerCallHistoryItem(
        id: m['id'] as String,
        conversationId: m['conversation_id'] as String,
        conversationTitle: m['conversation_title'] as String? ?? 'Cuộc gọi nội bộ',
        mediaType: m['media_type'] as String? ?? 'audio',
        status: m['status'] as String? ?? 'ringing',
        startedAt: DateTime.parse(m['started_at'] as String),
      );
    }).toList();
  }

  Future<MediaInitResult> initMediaUpload({
    required String baseUrl,
    required String accessToken,
    required String filename,
    required int sizeBytes,
    required String sha256,
    required Uint8List headerBytes,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/media/init',
      bearerToken: accessToken,
      body: {
        'filename': filename,
        'size_bytes': sizeBytes,
        'sha256': sha256,
        'header_base64': base64Encode(headerBytes),
      },
    );
    return MediaInitResult(
      attachmentId: json['attachment_id'] as String,
      detectedMime: json['detected_mime'] as String? ?? 'application/octet-stream',
      scanStatus: json['scan_status'] as String? ?? 'pending',
      deduplicated: json['deduplicated'] as bool? ?? false,
      objectKey: json['object_key'] as String? ?? '',
    );
  }

  Future<void> uploadMediaContent({
    required String baseUrl,
    required String accessToken,
    required String attachmentId,
    required Uint8List bytes,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/media/$attachmentId/upload',
      bearerToken: accessToken,
      body: {'content_base64': base64Encode(bytes)},
    );
  }

  Future<Uint8List> downloadMediaContent({
    required String baseUrl,
    required String accessToken,
    required String attachmentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: '/api/v1/media/$attachmentId/download',
      bearerToken: accessToken,
    );
    return base64Decode(json['content_base64'] as String? ?? '');
  }

  /// Streams a media attachment directly to [destPath] via native Rust core
  /// without Base64 RAM expansion.
  Future<bool> downloadMediaToFile({
    required String baseUrl,
    required String accessToken,
    required String attachmentId,
    required String destPath,
  }) async {
    final status = await _rustCore.lanHttpDownloadFile(
      url: '${_normalizeBaseUrl(baseUrl)}/api/v1/media/$attachmentId/stream',
      destPath: destPath,
      bearerToken: accessToken,
      pinnedCaPem: pinnedCaPem,
    );
    return status >= 200 && status < 300;
  }

  /// Uploads a local file directly as a raw binary body (up to 512 MiB).
  Future<Map<String, dynamic>> uploadMediaRawFile({
    required String baseUrl,
    required String accessToken,
    required String attachmentId,
    required String filePath,
    required String contentType,
  }) async {
    final res = await _rustCore.lanHttpUploadFile(
      method: 'PUT',
      url: '${_normalizeBaseUrl(baseUrl)}/api/v1/media/$attachmentId/upload-raw',
      filePath: filePath,
      contentType: contentType,
      bearerToken: accessToken,
      pinnedCaPem: pinnedCaPem,
    );
    if (res.statusCode >= 400) {
      throw HospitalApiException(res.statusCode, res.body);
    }
    return res.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(res.body) as Map<String, dynamic>;
  }

}
