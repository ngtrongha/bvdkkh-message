part of 'hospital_api_client.dart';

mixin _HospitalApiChatMixin on _HospitalApiClientBase {
  ConversationType _parseConversationType(String raw) => switch (raw) {
    'group' => ConversationType.group,
    'department' => ConversationType.department,
    'secret_e2ee' => ConversationType.secretE2ee,
    _ => ConversationType.direct,
  };

  String _conversationTypeToWire(ConversationType type) => switch (type) {
    ConversationType.direct => 'direct',
    ConversationType.group => 'group',
    ConversationType.department => 'department',
    ConversationType.secretE2ee => 'secret_e2ee',
  };

  Conversation _parseConversation(Map<String, dynamic> m) => Conversation(
    id: m['id'] as String,
    type: _parseConversationType(m['conv_type'] as String? ?? 'direct'),
    title: m['title'] as String? ?? 'Cuộc trò chuyện',
    departmentId: m['department_id'] as String?,
    peerUserId: m['peer_user_id'] as String?,
    isE2ee: m['is_e2ee'] as bool? ?? false,
    lastSeqId: (m['last_seq_id'] as num?)?.toInt() ?? 0,
    unreadCount: (m['unread_count'] as num?)?.toInt() ?? 0,
    lastMessagePreview: m['last_message_preview'] as String?,
    lastMessageAt: m['last_message_at'] == null
        ? null
        : DateTime.parse(m['last_message_at'] as String),
  );

  ChatMessage _parseMessage(Map<String, dynamic> m) {
    final kind = m['kind'] as String? ?? 'text';
    final rawBody = m['body'] as String? ?? '';
    final isUrgent = m['is_urgent'] as bool? ?? false;
    final recalledAt = m['recalled_at'];
    final body = MessageMediaCodec.decodeFromWire(
      kind: kind,
      rawBody: rawBody,
      isUrgent: isUrgent,
      isRecalled: recalledAt != null,
    );
    return ChatMessage(
      id: m['id'] as String,
      conversationId: m['conversation_id'] as String,
      clientMsgId: m['client_msg_id'] as String,
      senderId: m['sender_id'] as String,
      senderName: m['sender_name'] as String? ?? 'Nhân viên',
      seqId: (m['seq_id'] as num?)?.toInt() ?? 0,
      body: body,
      status: DeliveryStatus.delivered,
      createdAt: DateTime.parse(m['created_at'] as String),
      replyToId: m['reply_to_id'] as String?,
      isUrgent: isUrgent,
    );
  }

  Future<List<Conversation>> fetchConversations({
    required String baseUrl,
    required String accessToken,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/conversations',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map(_parseConversation).toList();
  }

  Future<Conversation> createConversation({
    required String baseUrl,
    required String accessToken,
    required ConversationType convType,
    required String title,
    List<String> memberIds = const [],
    String? departmentId,
    bool isE2ee = false,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/conversations',
      bearerToken: accessToken,
      body: {
        'conv_type': _conversationTypeToWire(convType),
        'title': title.trim(),
        'member_ids': memberIds,
        'department_id': departmentId,
        'is_e2ee': isE2ee,
      },
    );
    return _parseConversation(json);
  }

  Future<List<ChatMessage>> fetchMessages({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    int afterSeqId = 0,
    int? beforeSeqId,
    int limit = 100,
  }) async {
    final query = beforeSeqId != null
        ? 'before_seq_id=$beforeSeqId&limit=$limit'
        : 'after_seq_id=$afterSeqId&limit=$limit';
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/conversations/$conversationId/messages?$query',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map(_parseMessage).toList();
  }

  Future<Map<String, dynamic>> ackUrgentMessage({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String messageId,
  }) {
    return _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/conversations/$conversationId/messages/$messageId/ack',
      bearerToken: accessToken,
    );
  }

  Future<List<Map<String, dynamic>>> fetchUrgentMessageAcks({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String messageId,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/conversations/$conversationId/messages/$messageId/acks',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>();
  }

  ConversationMemberInfo _parseConversationMember(Map<String, dynamic> m) =>
      ConversationMemberInfo(
        userId: m['user_id'] as String,
        employeeCode: m['employee_code'] as String? ?? '',
        fullName: m['full_name'] as String? ?? '',
        title: m['title'] as String? ?? '',
        departmentId: m['department_id'] as String? ?? '',
        role: _parseRole(m['role'] as String? ?? 'staff'),
        memberRole: m['member_role'] as String? ?? 'member',
        presence: _parsePresence(m['presence'] as String? ?? 'offline'),
        avatarVersion: (m['avatar_version'] as num?)?.toInt() ?? 0,
      );

  Future<List<ConversationMemberInfo>> fetchConversationMembers({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/conversations/$conversationId/members',
      bearerToken: accessToken,
    );
    return list
        .cast<Map<String, dynamic>>()
        .map(_parseConversationMember)
        .toList();
  }

  Future<List<ConversationMemberInfo>> addConversationMembers({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required List<String> memberIds,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/conversations/$conversationId/members',
      bearerToken: accessToken,
      body: {'member_ids': memberIds},
    );
    return list
        .cast<Map<String, dynamic>>()
        .map(_parseConversationMember)
        .toList();
  }

  Future<List<ConversationMemberInfo>> removeConversationMember({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String userId,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/conversations/$conversationId/members/$userId',
      bearerToken: accessToken,
    );
    return list
        .cast<Map<String, dynamic>>()
        .map(_parseConversationMember)
        .toList();
  }

  Future<ChatMessage> sendMessageHttp({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String clientMsgId,
    required String kind,
    required String body,
    String? replyToId,
    bool isUrgent = false,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/conversations/$conversationId/messages',
      bearerToken: accessToken,
      body: {
        'client_msg_id': clientMsgId,
        'kind': kind,
        'body': body,
        'reply_to_id': replyToId,
        'is_urgent': isUrgent,
      },
    );
    return _parseMessage(json);
  }

  Future<void> recallMessage({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String messageId,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/conversations/$conversationId/messages/$messageId/recall',
      bearerToken: accessToken,
    );
  }

}
