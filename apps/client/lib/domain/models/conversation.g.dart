// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'conversation.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Conversation _$ConversationFromJson(Map<String, dynamic> json) =>
    _Conversation(
      id: json['id'] as String,
      type: $enumDecode(_$ConversationTypeEnumMap, json['type']),
      title: json['title'] as String,
      departmentId: json['departmentId'] as String?,
      peerUserId: json['peerUserId'] as String?,
      isE2ee: json['isE2ee'] as bool? ?? false,
      lastSeqId: (json['lastSeqId'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      pinned: json['pinned'] as bool? ?? false,
      hasUrgentUnread: json['hasUrgentUnread'] as bool? ?? false,
      lastMessagePreview: json['lastMessagePreview'] as String?,
      lastMessageAt: json['lastMessageAt'] == null
          ? null
          : DateTime.parse(json['lastMessageAt'] as String),
    );

Map<String, dynamic> _$ConversationToJson(_Conversation instance) =>
    <String, dynamic>{
      'id': instance.id,
      'type': _$ConversationTypeEnumMap[instance.type]!,
      'title': instance.title,
      'departmentId': instance.departmentId,
      'peerUserId': instance.peerUserId,
      'isE2ee': instance.isE2ee,
      'lastSeqId': instance.lastSeqId,
      'unreadCount': instance.unreadCount,
      'pinned': instance.pinned,
      'hasUrgentUnread': instance.hasUrgentUnread,
      'lastMessagePreview': instance.lastMessagePreview,
      'lastMessageAt': instance.lastMessageAt?.toIso8601String(),
    };

const _$ConversationTypeEnumMap = {
  ConversationType.direct: 'direct',
  ConversationType.group: 'group',
  ConversationType.department: 'department',
  ConversationType.secretE2ee: 'secretE2ee',
};
