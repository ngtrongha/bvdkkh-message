part of 'hospital_api_client.dart';

mixin _HospitalApiDocumentsMixin on _HospitalApiClientBase {
  // --- Personal Documents (My Document) ---

  StorageQuotaInfo _parseStorageQuota(Map<String, dynamic> m) {
    return StorageQuotaInfo(
      usedBytes: (m['used_bytes'] as num?)?.toInt() ?? 0,
      quotaBytes:
          (m['quota_bytes'] as num?)?.toInt() ?? kDefaultStorageQuotaBytes,
      fileCount: (m['file_count'] as num?)?.toInt() ?? 0,
      folderCount: (m['folder_count'] as num?)?.toInt() ?? 0,
    );
  }

  PersonalFolder _parsePersonalFolder(Map<String, dynamic> m) {
    return PersonalFolder(
      id: m['id'] as String,
      parentId: m['parent_id'] as String?,
      name: m['name'] as String? ?? '',
      createdAt: DateTime.parse(m['created_at'] as String),
      updatedAt: DateTime.parse(m['updated_at'] as String),
    );
  }

  PersonalDocument _parsePersonalDocument(Map<String, dynamic> m) {
    return PersonalDocument(
      id: m['id'] as String,
      folderId: m['folder_id'] as String?,
      name: m['name'] as String? ?? '',
      mimeType: m['mime_type'] as String? ?? 'application/octet-stream',
      sizeBytes: (m['size_bytes'] as num?)?.toInt() ?? 0,
      sha256: m['sha256'] as String? ?? '',
      scanStatus: m['scan_status'] as String? ?? 'clean',
      sourceAttachmentId: m['source_attachment_id'] as String?,
      createdAt: DateTime.parse(m['created_at'] as String),
      updatedAt: DateTime.parse(m['updated_at'] as String),
    );
  }

  Future<DocumentsWorkspace> fetchDocumentsWorkspace({
    required String baseUrl,
    required String accessToken,
    String? query,
  }) async {
    final trimmed = query?.trim() ?? '';
    final path = trimmed.isEmpty
        ? '/api/v1/documents'
        : '/api/v1/documents?q=${Uri.encodeQueryComponent(trimmed)}';
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: path,
      bearerToken: accessToken,
    );
    final foldersList = (json['folders'] as List?) ?? const [];
    final docsList = (json['documents'] as List?) ?? const [];
    return DocumentsWorkspace(
      quota: _parseStorageQuota(
        (json['quota'] as Map<String, dynamic>?) ?? const {},
      ),
      folders: foldersList
          .whereType<Map<String, dynamic>>()
          .map(_parsePersonalFolder)
          .toList(),
      documents: docsList
          .whereType<Map<String, dynamic>>()
          .map(_parsePersonalDocument)
          .toList(),
    );
  }

  Future<StorageQuotaInfo> fetchDocumentQuota({
    required String baseUrl,
    required String accessToken,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: '/api/v1/documents/quota',
      bearerToken: accessToken,
    );
    return _parseStorageQuota(json);
  }

  Future<PersonalFolder> createDocumentFolder({
    required String baseUrl,
    required String accessToken,
    String? parentId,
    required String name,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/documents/folders',
      bearerToken: accessToken,
      body: {'parent_id': parentId, 'name': name.trim()},
    );
    return _parsePersonalFolder(json);
  }

  Future<PersonalFolder> updateDocumentFolder({
    required String baseUrl,
    required String accessToken,
    required String folderId,
    required String name,
    String? parentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/documents/folders/$folderId',
      bearerToken: accessToken,
      body: {'name': name.trim(), 'parent_id': parentId},
    );
    return _parsePersonalFolder(json);
  }

  Future<StorageQuotaInfo> deleteDocumentFolder({
    required String baseUrl,
    required String accessToken,
    required String folderId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/documents/folders/$folderId',
      bearerToken: accessToken,
    );
    return _parseStorageQuota(json);
  }

  Future<PersonalDocument> uploadDocument({
    required String baseUrl,
    required String accessToken,
    String? folderId,
    required String filename,
    required Uint8List bytes,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/documents/upload',
      bearerToken: accessToken,
      body: {
        'folder_id': folderId,
        'filename': filename,
        'content_base64': base64Encode(bytes),
      },
    );
    return _parsePersonalDocument(json);
  }

  Future<PersonalDocument> saveAttachmentToDocuments({
    required String baseUrl,
    required String accessToken,
    required String attachmentId,
    String? folderId,
    String? filename,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/documents/from-attachment',
      bearerToken: accessToken,
      body: {
        'attachment_id': attachmentId,
        'folder_id': folderId,
        if (filename != null && filename.trim().isNotEmpty)
          'filename': filename.trim(),
      },
    );
    return _parsePersonalDocument(json);
  }

  Future<PersonalDocument> updateDocument({
    required String baseUrl,
    required String accessToken,
    required String documentId,
    required String name,
    String? folderId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/documents/$documentId',
      bearerToken: accessToken,
      body: {'name': name.trim(), 'folder_id': folderId},
    );
    return _parsePersonalDocument(json);
  }

  Future<StorageQuotaInfo> deleteDocument({
    required String baseUrl,
    required String accessToken,
    required String documentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/documents/$documentId',
      bearerToken: accessToken,
    );
    return _parseStorageQuota(json);
  }

  Future<Uint8List> downloadDocument({
    required String baseUrl,
    required String accessToken,
    required String documentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: '/api/v1/documents/$documentId/download',
      bearerToken: accessToken,
    );
    return base64Decode(json['content_base64'] as String? ?? '');
  }

  Future<DocumentToAttachmentResult> documentToAttachment({
    required String baseUrl,
    required String accessToken,
    required String documentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/documents/$documentId/to-attachment',
      bearerToken: accessToken,
    );
    return DocumentToAttachmentResult(
      attachmentId: json['attachment_id'] as String,
      fileName: json['file_name'] as String? ?? '',
      mimeType: json['mime_type'] as String? ?? 'application/octet-stream',
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
      sha256: json['sha256'] as String? ?? '',
      scanStatus: json['scan_status'] as String? ?? 'clean',
    );
  }
}
