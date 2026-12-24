import 'package:freezed_annotation/freezed_annotation.dart';

part 'message.freezed.dart';
part 'message.g.dart';

enum DeliveryStatus { queued, sending, sent, delivered, seen, failed }

@freezed
sealed class MessageBody with _$MessageBody {
  const factory MessageBody.text({required String text}) = TextMessageBody;

  const factory MessageBody.image({
    required String fileName,
    required int sizeBytes,
    String? attachmentId,
    String? mimeType,
    String? sha256,
    String? localPath,
  }) = ImageMessageBody;

  const factory MessageBody.file({
    required String fileName,
    required String mimeType,
    required int sizeBytes,
    String? attachmentId,
    String? sha256,
    String? localPath,
  }) = FileMessageBody;

  const factory MessageBody.voice({
    required int durationSeconds,
    String? fileName,
    String? mimeType,
    int? sizeBytes,
    String? attachmentId,
    String? sha256,
    String? localPath,
  }) = VoiceMessageBody;

  const factory MessageBody.urgentAlert({
    required String text,
    @Default(false) bool acknowledged,
  }) = UrgentAlertMessageBody;

  const factory MessageBody.recalled() = RecalledMessageBody;

  factory MessageBody.fromJson(Map<String, dynamic> json) =>
      _$MessageBodyFromJson(json);
}

@freezed
abstract class ChatMessage with _$ChatMessage {
  const factory ChatMessage({
    required String id,
    required String conversationId,
    required String clientMsgId,
    required String senderId,
    required String senderName,
    required int seqId,
    required MessageBody body,
    required DeliveryStatus status,
    required DateTime createdAt,
    String? replyToId,
    @Default(false) bool isUrgent,
  }) = _ChatMessage;

  factory ChatMessage.fromJson(Map<String, dynamic> json) =>
      _$ChatMessageFromJson(json);
}
