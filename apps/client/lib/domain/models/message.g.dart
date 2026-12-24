// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'message.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TextMessageBody _$TextMessageBodyFromJson(Map<String, dynamic> json) =>
    TextMessageBody(
      text: json['text'] as String,
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$TextMessageBodyToJson(TextMessageBody instance) =>
    <String, dynamic>{'text': instance.text, 'runtimeType': instance.$type};

ImageMessageBody _$ImageMessageBodyFromJson(Map<String, dynamic> json) =>
    ImageMessageBody(
      fileName: json['fileName'] as String,
      sizeBytes: (json['sizeBytes'] as num).toInt(),
      attachmentId: json['attachmentId'] as String?,
      mimeType: json['mimeType'] as String?,
      sha256: json['sha256'] as String?,
      localPath: json['localPath'] as String?,
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$ImageMessageBodyToJson(ImageMessageBody instance) =>
    <String, dynamic>{
      'fileName': instance.fileName,
      'sizeBytes': instance.sizeBytes,
      'attachmentId': instance.attachmentId,
      'mimeType': instance.mimeType,
      'sha256': instance.sha256,
      'localPath': instance.localPath,
      'runtimeType': instance.$type,
    };

FileMessageBody _$FileMessageBodyFromJson(Map<String, dynamic> json) =>
    FileMessageBody(
      fileName: json['fileName'] as String,
      mimeType: json['mimeType'] as String,
      sizeBytes: (json['sizeBytes'] as num).toInt(),
      attachmentId: json['attachmentId'] as String?,
      sha256: json['sha256'] as String?,
      localPath: json['localPath'] as String?,
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$FileMessageBodyToJson(FileMessageBody instance) =>
    <String, dynamic>{
      'fileName': instance.fileName,
      'mimeType': instance.mimeType,
      'sizeBytes': instance.sizeBytes,
      'attachmentId': instance.attachmentId,
      'sha256': instance.sha256,
      'localPath': instance.localPath,
      'runtimeType': instance.$type,
    };

VoiceMessageBody _$VoiceMessageBodyFromJson(Map<String, dynamic> json) =>
    VoiceMessageBody(
      durationSeconds: (json['durationSeconds'] as num).toInt(),
      fileName: json['fileName'] as String?,
      mimeType: json['mimeType'] as String?,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt(),
      attachmentId: json['attachmentId'] as String?,
      sha256: json['sha256'] as String?,
      localPath: json['localPath'] as String?,
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$VoiceMessageBodyToJson(VoiceMessageBody instance) =>
    <String, dynamic>{
      'durationSeconds': instance.durationSeconds,
      'fileName': instance.fileName,
      'mimeType': instance.mimeType,
      'sizeBytes': instance.sizeBytes,
      'attachmentId': instance.attachmentId,
      'sha256': instance.sha256,
      'localPath': instance.localPath,
      'runtimeType': instance.$type,
    };

UrgentAlertMessageBody _$UrgentAlertMessageBodyFromJson(
  Map<String, dynamic> json,
) => UrgentAlertMessageBody(
  text: json['text'] as String,
  acknowledged: json['acknowledged'] as bool? ?? false,
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$UrgentAlertMessageBodyToJson(
  UrgentAlertMessageBody instance,
) => <String, dynamic>{
  'text': instance.text,
  'acknowledged': instance.acknowledged,
  'runtimeType': instance.$type,
};

RecalledMessageBody _$RecalledMessageBodyFromJson(Map<String, dynamic> json) =>
    RecalledMessageBody($type: json['runtimeType'] as String?);

Map<String, dynamic> _$RecalledMessageBodyToJson(
  RecalledMessageBody instance,
) => <String, dynamic>{'runtimeType': instance.$type};

_ChatMessage _$ChatMessageFromJson(Map<String, dynamic> json) => _ChatMessage(
  id: json['id'] as String,
  conversationId: json['conversationId'] as String,
  clientMsgId: json['clientMsgId'] as String,
  senderId: json['senderId'] as String,
  senderName: json['senderName'] as String,
  seqId: (json['seqId'] as num).toInt(),
  body: MessageBody.fromJson(json['body'] as Map<String, dynamic>),
  status: $enumDecode(_$DeliveryStatusEnumMap, json['status']),
  createdAt: DateTime.parse(json['createdAt'] as String),
  replyToId: json['replyToId'] as String?,
  isUrgent: json['isUrgent'] as bool? ?? false,
);

Map<String, dynamic> _$ChatMessageToJson(_ChatMessage instance) =>
    <String, dynamic>{
      'id': instance.id,
      'conversationId': instance.conversationId,
      'clientMsgId': instance.clientMsgId,
      'senderId': instance.senderId,
      'senderName': instance.senderName,
      'seqId': instance.seqId,
      'body': instance.body,
      'status': _$DeliveryStatusEnumMap[instance.status]!,
      'createdAt': instance.createdAt.toIso8601String(),
      'replyToId': instance.replyToId,
      'isUrgent': instance.isUrgent,
    };

const _$DeliveryStatusEnumMap = {
  DeliveryStatus.queued: 'queued',
  DeliveryStatus.sending: 'sending',
  DeliveryStatus.sent: 'sent',
  DeliveryStatus.delivered: 'delivered',
  DeliveryStatus.seen: 'seen',
  DeliveryStatus.failed: 'failed',
};
