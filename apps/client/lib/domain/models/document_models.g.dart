// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'document_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_StorageQuotaInfo _$StorageQuotaInfoFromJson(Map<String, dynamic> json) =>
    _StorageQuotaInfo(
      usedBytes: (json['usedBytes'] as num?)?.toInt() ?? 0,
      quotaBytes:
          (json['quotaBytes'] as num?)?.toInt() ?? kDefaultStorageQuotaBytes,
      fileCount: (json['fileCount'] as num?)?.toInt() ?? 0,
      folderCount: (json['folderCount'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$StorageQuotaInfoToJson(_StorageQuotaInfo instance) =>
    <String, dynamic>{
      'usedBytes': instance.usedBytes,
      'quotaBytes': instance.quotaBytes,
      'fileCount': instance.fileCount,
      'folderCount': instance.folderCount,
    };

_PersonalFolder _$PersonalFolderFromJson(Map<String, dynamic> json) =>
    _PersonalFolder(
      id: json['id'] as String,
      parentId: json['parentId'] as String?,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );

Map<String, dynamic> _$PersonalFolderToJson(_PersonalFolder instance) =>
    <String, dynamic>{
      'id': instance.id,
      'parentId': instance.parentId,
      'name': instance.name,
      'createdAt': instance.createdAt.toIso8601String(),
      'updatedAt': instance.updatedAt.toIso8601String(),
    };

_PersonalDocument _$PersonalDocumentFromJson(Map<String, dynamic> json) =>
    _PersonalDocument(
      id: json['id'] as String,
      folderId: json['folderId'] as String?,
      name: json['name'] as String,
      mimeType: json['mimeType'] as String,
      sizeBytes: (json['sizeBytes'] as num).toInt(),
      sha256: json['sha256'] as String? ?? '',
      scanStatus: json['scanStatus'] as String? ?? 'clean',
      sourceAttachmentId: json['sourceAttachmentId'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );

Map<String, dynamic> _$PersonalDocumentToJson(_PersonalDocument instance) =>
    <String, dynamic>{
      'id': instance.id,
      'folderId': instance.folderId,
      'name': instance.name,
      'mimeType': instance.mimeType,
      'sizeBytes': instance.sizeBytes,
      'sha256': instance.sha256,
      'scanStatus': instance.scanStatus,
      'sourceAttachmentId': instance.sourceAttachmentId,
      'createdAt': instance.createdAt.toIso8601String(),
      'updatedAt': instance.updatedAt.toIso8601String(),
    };

_DocumentsWorkspace _$DocumentsWorkspaceFromJson(Map<String, dynamic> json) =>
    _DocumentsWorkspace(
      quota: StorageQuotaInfo.fromJson(json['quota'] as Map<String, dynamic>),
      folders:
          (json['folders'] as List<dynamic>?)
              ?.map((e) => PersonalFolder.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <PersonalFolder>[],
      documents:
          (json['documents'] as List<dynamic>?)
              ?.map((e) => PersonalDocument.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <PersonalDocument>[],
    );

Map<String, dynamic> _$DocumentsWorkspaceToJson(_DocumentsWorkspace instance) =>
    <String, dynamic>{
      'quota': instance.quota,
      'folders': instance.folders,
      'documents': instance.documents,
    };
