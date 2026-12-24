import 'package:freezed_annotation/freezed_annotation.dart';

part 'document_models.freezed.dart';
part 'document_models.g.dart';

/// Default personal document storage quota per user: 100 MiB (104,857,600 bytes).
const int kDefaultStorageQuotaBytes = 100 * 1024 * 1024;

/// Maximum configurable storage quota per user: 100 GiB.
const int kMaxStorageQuotaBytes = 100 * 1024 * 1024 * 1024;

/// Maximum single document upload size: 25 MiB.
const int kMaxDocumentFileBytes = 25 * 1024 * 1024;

/// Maximum folder nesting depth.
const int kMaxFolderDepth = 10;

@freezed
abstract class StorageQuotaInfo with _$StorageQuotaInfo {
  const StorageQuotaInfo._();

  const factory StorageQuotaInfo({
    @Default(0) int usedBytes,
    @Default(kDefaultStorageQuotaBytes) int quotaBytes,
    @Default(0) int fileCount,
    @Default(0) int folderCount,
  }) = _StorageQuotaInfo;

  factory StorageQuotaInfo.fromJson(Map<String, dynamic> json) =>
      _$StorageQuotaInfoFromJson(json);

  double get usageRatio {
    if (quotaBytes <= 0) return usedBytes > 0 ? 1.0 : 0.0;
    return (usedBytes / quotaBytes).clamp(0.0, 1.0);
  }

  int get remainingBytes => quotaBytes > usedBytes ? quotaBytes - usedBytes : 0;

  bool get isOverQuota => usedBytes > quotaBytes;

  bool get isNearQuota => quotaBytes > 0 && usedBytes / quotaBytes >= 0.8;

  bool get isCriticalQuota => quotaBytes > 0 && usedBytes / quotaBytes >= 0.95;
}

@freezed
abstract class PersonalFolder with _$PersonalFolder {
  const factory PersonalFolder({
    required String id,
    String? parentId,
    required String name,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _PersonalFolder;

  factory PersonalFolder.fromJson(Map<String, dynamic> json) =>
      _$PersonalFolderFromJson(json);
}

@freezed
abstract class PersonalDocument with _$PersonalDocument {
  const PersonalDocument._();

  const factory PersonalDocument({
    required String id,
    String? folderId,
    required String name,
    required String mimeType,
    required int sizeBytes,
    @Default('') String sha256,
    @Default('clean') String scanStatus,
    String? sourceAttachmentId,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _PersonalDocument;

  factory PersonalDocument.fromJson(Map<String, dynamic> json) =>
      _$PersonalDocumentFromJson(json);

  bool get isImage => mimeType.startsWith('image/');

  String get extension {
    final dot = name.lastIndexOf('.');
    return dot >= 0 ? name.substring(dot + 1).toLowerCase() : '';
  }
}

@freezed
abstract class DocumentsWorkspace with _$DocumentsWorkspace {
  const factory DocumentsWorkspace({
    required StorageQuotaInfo quota,
    @Default(<PersonalFolder>[]) List<PersonalFolder> folders,
    @Default(<PersonalDocument>[]) List<PersonalDocument> documents,
  }) = _DocumentsWorkspace;

  factory DocumentsWorkspace.fromJson(Map<String, dynamic> json) =>
      _$DocumentsWorkspaceFromJson(json);
}

final class DocumentToAttachmentResult {
  const DocumentToAttachmentResult({
    required this.attachmentId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.sha256,
    required this.scanStatus,
  });

  final String attachmentId;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String sha256;
  final String scanStatus;
}
