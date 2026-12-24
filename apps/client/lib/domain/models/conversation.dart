import 'package:freezed_annotation/freezed_annotation.dart';

part 'conversation.freezed.dart';
part 'conversation.g.dart';

enum ConversationType { direct, group, department, secretE2ee }

@freezed
abstract class Conversation with _$Conversation {
  const factory Conversation({
    required String id,
    required ConversationType type,
    required String title,
    String? departmentId,
    String? peerUserId,
    @Default(false) bool isE2ee,
    @Default(0) int lastSeqId,
    @Default(0) int unreadCount,
    @Default(false) bool pinned,
    @Default(false) bool hasUrgentUnread,
    String? lastMessagePreview,
    DateTime? lastMessageAt,
  }) = _Conversation;

  factory Conversation.fromJson(Map<String, dynamic> json) =>
      _$ConversationFromJson(json);
}
