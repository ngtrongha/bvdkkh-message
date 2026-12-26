import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/conversation.dart';
import '../../domain/models/department.dart';
import '../../domain/models/message.dart';
import '../../domain/models/message_media_codec.dart';
import '../../domain/models/staff_user.dart';
import '../local/db/app_database.dart';
import '../local/preferences/app_preferences.dart';
import '../remote/hospital_api_client.dart';
import '../remote/rust_core_service.dart';

/// Offline-First Repository: Drift is the single source of truth for UI streams.
/// Outgoing messages are written immediately with status `sending` and queued
/// atomically in `local_outbox_queue` for the Rust WebSocket engine to drain.
class ChatRepository {
  ChatRepository({
    required AppDatabase database,
    required AppPreferences preferences,
    required RustCoreService rustCore,
  }) : _db = database,
       _prefs = preferences,
       _rustCore = rustCore;

  final AppDatabase _db;
  final AppPreferences _prefs;
  final RustCoreService _rustCore;
  final Uuid _uuid = const Uuid();

  Stream<List<Conversation>> watchConversations() {
    return _db.watchConversations().map(
      (rows) => rows.map(_mapConversation).toList(),
    );
  }

  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    return _db
        .watchMessages(conversationId)
        .map((rows) => rows.map(_mapMessage).toList());
  }

  Stream<List<Department>> watchDepartments() {
    return _db.watchDepartments().map(
      (rows) => rows
          .map(
            (r) => Department(
              id: r.id,
              parentId: r.parentId,
              code: r.code,
              name: r.name,
              sortOrder: r.sortOrder,
              unitType: DepartmentUnitTypeX.fromWire(r.unitType),
              description: r.description,
              isActive: r.isActive,
            ),
          )
          .toList(),
    );
  }

  Stream<List<StaffUser>> watchUsers() {
    return _db.watchUsers().map((rows) {
      return rows.map((r) {
        final role = UserRole.values.firstWhere(
          (v) => v.name == r.role,
          orElse: () => UserRole.staff,
        );
        final presence = PresenceStatus.values.firstWhere(
          (v) => v.name == r.presence,
          orElse: () => PresenceStatus.offline,
        );
        return StaffUser(
          id: r.id,
          employeeCode: r.employeeCode,
          fullName: r.fullName,
          title: r.title,
          departmentId: r.departmentId,
          role: role,
          presence: presence,
          positionId: r.positionId,
          positionName: r.positionName,
          avatarVersion: r.avatarVersion,
        );
      }).toList();
    });
  }

  Future<void> updateLocalUserPresence(String userId, PresenceStatus status) {
    return _db.updateUserPresence(userId, status.name);
  }

  Future<void> updateLocalUserAvatarVersion(String userId, int avatarVersion) {
    return _db.updateUserAvatarVersion(userId, avatarVersion);
  }

  Future<void> updateLocalUserProfile({
    required String userId,
    required String fullName,
    required String title,
  }) {
    final trimmedName = fullName.trim();
    return (_db.update(_db.localUsers)..where((u) => u.id.equals(userId))).write(
      LocalUsersCompanion(
        fullName: Value(trimmedName),
        fullNameNormalized: Value(
          _rustCore.normalizeVietnameseForSearch(trimmedName),
        ),
        title: Value(title.trim()),
      ),
    );
  }

  Future<void> replaceLocalDepartments(List<Department> departments) {
    return _db.replaceDepartments(
      departments
          .where((d) => d.isActive)
          .map(
            (d) => LocalDepartmentsCompanion.insert(
              id: d.id,
              parentId: Value(d.parentId),
              code: d.code,
              name: d.name,
              sortOrder: Value(d.sortOrder),
              unitType: Value(d.unitType.wireValue),
              description: Value(d.description),
              isActive: Value(d.isActive),
            ),
          )
          .toList(),
    );
  }

  Future<Conversation?> findDirectConversationByPeer(
    String peerUserId, {
    String? fallbackTitle,
  }) async {
    final row = await _db.findDirectConversationByPeer(
      peerUserId,
      fallbackTitle: fallbackTitle,
    );
    return row == null ? null : _mapConversation(row);
  }

  Future<void> setConversationPinned(String conversationId, bool pinned) =>
      _db.setConversationPinned(conversationId, pinned);

  Future<void> markConversationRead(String conversationId) =>
      _db.markConversationRead(conversationId);

  Future<void> deleteLocalConversation(String conversationId) =>
      _db.deleteLocalConversation(conversationId);

  Future<String> createLocalConversation({
    required ConversationType type,
    required String title,
    String? departmentId,
    String? peerUserId,
    String? currentUserId,
    bool isE2ee = false,
  }) async {
    if (type == ConversationType.direct &&
        peerUserId != null &&
        currentUserId != null &&
        peerUserId == currentUserId) {
      throw ArgumentError('Không thể tự nhắn tin cho chính mình');
    }
    if (type == ConversationType.direct &&
        peerUserId != null &&
        peerUserId.isNotEmpty) {
      final existing = await _db.findDirectConversationByPeer(
        peerUserId,
        fallbackTitle: title,
      );
      if (existing != null) {
        if (existing.peerUserId == null || existing.peerUserId!.isEmpty) {
          await (_db.update(
            _db.localConversations,
          )..where((t) => t.id.equals(existing.id))).write(
            LocalConversationsCompanion(peerUserId: Value(peerUserId)),
          );
        }
        return existing.id;
      }
    }
    final id = _uuid.v4();
    await _db
        .into(_db.localConversations)
        .insert(
          LocalConversationsCompanion.insert(
            id: id,
            type: type.name,
            title: title.trim(),
            departmentId: Value(departmentId),
            peerUserId: Value(peerUserId),
            isE2ee: Value(isE2ee),
            lastMessageAt: Value(DateTime.now()),
          ),
        );
    return id;
  }

  Future<void> recallMessage(
    String messageId, {
    HospitalApiClient? liveApi,
    String? baseUrl,
    String? accessToken,
    String? conversationId,
  }) async {
    await _db.markMessageRecalled(messageId);
    if (liveApi != null &&
        baseUrl != null &&
        accessToken != null &&
        conversationId != null) {
      try {
        await liveApi.recallMessage(
          baseUrl: baseUrl,
          accessToken: accessToken,
          conversationId: conversationId,
          messageId: messageId,
        );
      } catch (_) {}
    }
  }

  Future<void> wipeForShiftLogout() async {
    await _db.wipeAllForShiftLogout();
    await _prefs.clearAllForShiftLogout();
  }

  String loadDraft(String conversationId) => _prefs.getDraft(conversationId);

  Future<void> saveDraft(String conversationId, String text) =>
      _prefs.setDraft(conversationId, text);

  Future<int> loadOlderMessages({
    required HospitalApiClient api,
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required int beforeSeqId,
    int limit = 50,
  }) async {
    final messages = await api.fetchMessages(
      baseUrl: baseUrl,
      accessToken: accessToken,
      conversationId: conversationId,
      beforeSeqId: beforeSeqId,
      limit: limit,
    );
    for (final m in messages) {
      final searchText = MessageMediaCodec.searchTextForBody(m.body);
      final preview = MessageMediaCodec.previewTextForBody(
        m.body,
        isUrgent: m.isUrgent,
      );
      await _db.upsertIncomingMessage(
        message: LocalMessagesCompanion.insert(
          id: m.id,
          conversationId: m.conversationId,
          clientMsgId: m.clientMsgId,
          senderId: m.senderId,
          senderName: m.senderName,
          seqId: Value(m.seqId),
          kind: MessageMediaCodec.kindOfBody(m.body),
          bodyJson: jsonEncode(m.body.toJson()),
          searchText: searchText,
          searchNormalized: _rustCore.normalizeVietnameseForSearch(searchText),
          status: m.status.name,
          replyToId: Value(m.replyToId),
          isUrgent: Value(m.isUrgent),
          createdAt: m.createdAt,
          createdAtMs: Value(m.createdAt.millisecondsSinceEpoch),
        ),
        previewText: preview,
        timestamp: m.createdAt,
        isUrgent: m.isUrgent,
      );
    }
    return messages.length;
  }

  Future<void> syncAllFromServer({
    required HospitalApiClient api,
    required String baseUrl,
    required String accessToken,
    String? currentUserId,
  }) async {
    final departments = await api.fetchDepartments(
      baseUrl: baseUrl,
      accessToken: accessToken,
    );
    await _db.replaceDepartments(
      departments
          .map(
            (d) => LocalDepartmentsCompanion.insert(
              id: d.id,
              parentId: Value(d.parentId),
              code: d.code,
              name: d.name,
              sortOrder: Value(d.sortOrder),
              unitType: Value(d.unitType.wireValue),
              description: Value(d.description),
              isActive: Value(d.isActive),
            ),
          )
          .toList(),
    );

    final staff = await api.fetchStaff(
      baseUrl: baseUrl,
      accessToken: accessToken,
    );
    await _db.replaceUsers(
      staff
          .map(
            (s) => LocalUsersCompanion.insert(
              id: s.id,
              employeeCode: s.employeeCode,
              fullName: s.fullName,
              fullNameNormalized: _rustCore.normalizeVietnameseForSearch(
                s.fullName,
              ),
              title: Value(s.title),
              departmentId: s.departmentId,
              role: s.role.name,
              presence: Value(s.presence.name),
              positionId: Value(s.positionId),
              positionName: Value(s.positionName),
              avatarVersion: Value(s.avatarVersion),
            ),
          )
          .toList(),
    );

    final rawConversations = await api.fetchConversations(
      baseUrl: baseUrl,
      accessToken: accessToken,
    );
    final conversations = rawConversations
        .where(
          (c) =>
              !(c.type == ConversationType.direct &&
                  currentUserId != null &&
                  c.peerUserId != null &&
                  c.peerUserId == currentUserId),
        )
        .toList();
    final serverConvIds = conversations.map((c) => c.id).toSet();
    final localConvs = await _db.select(_db.localConversations).get();
    for (final lc in localConvs) {
      if (!serverConvIds.contains(lc.id)) {
        await (_db.delete(_db.localMessages)
              ..where((m) => m.conversationId.equals(lc.id)))
            .go();
        await (_db.delete(_db.localConversations)
              ..where((c) => c.id.equals(lc.id)))
            .go();
      }
    }
    await _db.upsertConversations(
      conversations
          .map(
            (c) => LocalConversationsCompanion.insert(
              id: c.id,
              type: c.type.name,
              title: c.title,
              departmentId: Value(c.departmentId),
              peerUserId: Value(c.peerUserId),
              isE2ee: Value(c.isE2ee),
              lastSeqId: Value(c.lastSeqId),
              unreadCount: Value(c.unreadCount),
              lastMessagePreview: Value(c.lastMessagePreview),
              lastMessageAt: Value(c.lastMessageAt),
            ),
          )
          .toList(),
    );

    for (final conv in conversations) {
      final messages = await api.fetchMessages(
        baseUrl: baseUrl,
        accessToken: accessToken,
        conversationId: conv.id,
        limit: 100,
      );
      for (final m in messages) {
        final searchText = MessageMediaCodec.searchTextForBody(m.body);
        final preview = MessageMediaCodec.previewTextForBody(
          m.body,
          isUrgent: m.isUrgent,
        );
        final normalized = _rustCore.normalizeVietnameseForSearch(searchText);
        await _db.upsertIncomingMessage(
          message: LocalMessagesCompanion.insert(
            id: m.id,
            conversationId: m.conversationId,
            clientMsgId: m.clientMsgId,
            senderId: m.senderId,
            senderName: m.senderName,
            seqId: Value(m.seqId),
            kind: MessageMediaCodec.kindOfBody(m.body),
            bodyJson: jsonEncode(m.body.toJson()),
            searchText: searchText,
            searchNormalized: normalized,
            status: m.status.name,
            isUrgent: Value(m.isUrgent),
            createdAt: m.createdAt,
            createdAtMs: Value(m.createdAt.millisecondsSinceEpoch),
          ),
          previewText: preview,
          timestamp: m.createdAt,
          isUrgent: m.isUrgent,
        );
      }
    }
  }

  Future<void> upsertServerConversation(Conversation c) {
    return _db.upsertConversations([
      LocalConversationsCompanion.insert(
        id: c.id,
        type: c.type.name,
        title: c.title,
        departmentId: Value(c.departmentId),
        peerUserId: Value(c.peerUserId),
        isE2ee: Value(c.isE2ee),
        lastSeqId: Value(c.lastSeqId),
        lastMessagePreview: Value(c.lastMessagePreview),
        lastMessageAt: Value(c.lastMessageAt ?? DateTime.now()),
      ),
    ]);
  }

  Future<void> sendTextMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String text,
    bool isUrgent = false,
    String? replyToId,
    HospitalApiClient? liveApi,
    String? baseUrl,
    String? accessToken,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final now = DateTime.now();
    final msgId = _uuid.v4();
    final clientMsgId = _uuid.v4();
    final body = isUrgent
        ? MessageBody.urgentAlert(text: trimmed)
        : MessageBody.text(text: trimmed);
    final bodyJson = jsonEncode(body.toJson());
    final normalized = _rustCore.normalizeVietnameseForSearch(trimmed);

    final outboxPayload = jsonEncode({
      'event': 'send_message',
      'payload': {
        'conversation_id': conversationId,
        'client_msg_id': clientMsgId,
        'kind': isUrgent ? 'urgent_alert' : 'text',
        'body': trimmed,
        'reply_to_id': replyToId,
        'is_urgent': isUrgent,
      },
    });

    await _db.insertOutgoingMessageAndQueue(
      message: LocalMessagesCompanion.insert(
        id: msgId,
        conversationId: conversationId,
        clientMsgId: clientMsgId,
        senderId: senderId,
        senderName: senderName,
        seqId: const Value(0),
        kind: isUrgent ? 'urgent_alert' : 'text',
        bodyJson: bodyJson,
        searchText: trimmed,
        searchNormalized: normalized,
        status: DeliveryStatus.sending.name,
        replyToId: Value(replyToId),
        isUrgent: Value(isUrgent),
        createdAt: now,
        createdAtMs: Value(now.millisecondsSinceEpoch),
      ),
      outboxItem: LocalOutboxQueueCompanion.insert(
        clientMsgId: clientMsgId,
        conversationId: conversationId,
        payloadJson: outboxPayload,
        createdAt: now,
      ),
      previewText: isUrgent ? '[KHẨN] $trimmed' : trimmed,
      timestamp: now,
      isUrgent: isUrgent,
    );

    await _prefs.setDraft(conversationId, '');

    if (accessToken != null && baseUrl != null) {
      try {
        await _rustCore.wsSendEvent(outboxPayload);
      } catch (_) {
        if (liveApi != null) {
          try {
            final serverMsg = await liveApi.sendMessageHttp(
              baseUrl: baseUrl,
              accessToken: accessToken,
              conversationId: conversationId,
              clientMsgId: clientMsgId,
              kind: isUrgent ? 'urgent_alert' : 'text',
              body: trimmed,
              replyToId: replyToId,
              isUrgent: isUrgent,
            );
            await _db.markMessageAck(
              clientMsgId: clientMsgId,
              seqId: serverMsg.seqId,
              serverCreatedAt: serverMsg.createdAt,
            );
            await _db.removeOutboxItem(clientMsgId);
          } catch (_) {
            // Leave in outbox queue for retry on reconnect
          }
        }
      }
    }
  }

  /// Uploads an image/file/voice attachment (when live) and inserts/dispatches the chat message.
  Future<({String? attachmentId, String? error})> sendMediaMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String kind,
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
    int durationSeconds = 0,
    String? localPath,
    HospitalApiClient? liveApi,
    String? baseUrl,
    String? accessToken,
  }) async {
    final digest = sha256.convert(bytes).toString();
    String? attachmentId;

    if (liveApi != null && baseUrl != null && accessToken != null) {
      try {
        final headerLen = bytes.length < 256 ? bytes.length : 256;
        final initRes = await liveApi.initMediaUpload(
          baseUrl: baseUrl,
          accessToken: accessToken,
          filename: fileName,
          sizeBytes: bytes.length,
          sha256: digest,
          headerBytes: bytes.sublist(0, headerLen),
        );
        attachmentId = initRes.attachmentId;
        if (!initRes.deduplicated) {
          await liveApi.uploadMediaContent(
            baseUrl: baseUrl,
            accessToken: accessToken,
            attachmentId: attachmentId,
            bytes: bytes,
          );
        }
      } on HospitalApiException catch (err) {
        return (attachmentId: null, error: err.message);
      } catch (err) {
        return (attachmentId: null, error: 'Không thể tải tệp lên máy chủ: $err');
      }
    }

    final body = switch (kind) {
      'image' => MessageBody.image(
        fileName: fileName,
        sizeBytes: bytes.length,
        attachmentId: attachmentId,
        mimeType: mimeType,
        sha256: digest,
        localPath: localPath,
      ),
      'voice' => MessageBody.voice(
        durationSeconds: durationSeconds,
        fileName: fileName,
        mimeType: mimeType,
        sizeBytes: bytes.length,
        attachmentId: attachmentId,
        sha256: digest,
        localPath: localPath,
      ),
      _ => MessageBody.file(
        fileName: fileName,
        mimeType: mimeType,
        sizeBytes: bytes.length,
        attachmentId: attachmentId,
        sha256: digest,
        localPath: localPath,
      ),
    };

    final wireBody = MessageMediaCodec.encodeMediaPayload(
      attachmentId: attachmentId,
      fileName: fileName,
      mimeType: mimeType,
      sizeBytes: bytes.length,
      sha256: digest,
      durationSeconds: durationSeconds,
    );

    final now = DateTime.now();
    final msgId = _uuid.v4();
    final clientMsgId = _uuid.v4();
    final searchText = MessageMediaCodec.searchTextForBody(body);
    final preview = MessageMediaCodec.previewTextForBody(body);
    final normalized = _rustCore.normalizeVietnameseForSearch(searchText);

    final outboxPayload = jsonEncode({
      'event': 'send_message',
      'payload': {
        'conversation_id': conversationId,
        'client_msg_id': clientMsgId,
        'kind': kind,
        'body': wireBody,
        'reply_to_id': null,
        'is_urgent': false,
      },
    });

    await _db.insertOutgoingMessageAndQueue(
      message: LocalMessagesCompanion.insert(
        id: msgId,
        conversationId: conversationId,
        clientMsgId: clientMsgId,
        senderId: senderId,
        senderName: senderName,
        seqId: const Value(0),
        kind: kind,
        bodyJson: jsonEncode(body.toJson()),
        searchText: searchText,
        searchNormalized: normalized,
        status: DeliveryStatus.sending.name,
        isUrgent: const Value(false),
        createdAt: now,
        createdAtMs: Value(now.millisecondsSinceEpoch),
      ),
      outboxItem: LocalOutboxQueueCompanion.insert(
        clientMsgId: clientMsgId,
        conversationId: conversationId,
        payloadJson: outboxPayload,
        createdAt: now,
      ),
      previewText: preview,
      timestamp: now,
      isUrgent: false,
    );

    if (accessToken != null && baseUrl != null) {
      try {
        await _rustCore.wsSendEvent(outboxPayload);
      } catch (_) {
        if (liveApi != null) {
          try {
            final serverMsg = await liveApi.sendMessageHttp(
              baseUrl: baseUrl,
              accessToken: accessToken,
              conversationId: conversationId,
              clientMsgId: clientMsgId,
              kind: kind,
              body: wireBody,
            );
            await _db.markMessageAck(
              clientMsgId: clientMsgId,
              seqId: serverMsg.seqId,
              serverCreatedAt: serverMsg.createdAt,
            );
            await _db.removeOutboxItem(clientMsgId);
          } catch (_) {}
        }
      }
    }

    return (attachmentId: attachmentId, error: null);
  }

  /// Sends a message referencing an already-uploaded server attachment (zero-copy from My Document).
  Future<void> sendExistingAttachmentMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String kind,
    String? attachmentId,
    required String fileName,
    required String mimeType,
    required int sizeBytes,
    required String sha256Hex,
    String? localPath,
    HospitalApiClient? liveApi,
    String? baseUrl,
    String? accessToken,
  }) async {
    final body = switch (kind) {
      'image' => MessageBody.image(
        fileName: fileName,
        sizeBytes: sizeBytes,
        attachmentId: attachmentId,
        mimeType: mimeType,
        sha256: sha256Hex,
        localPath: localPath,
      ),
      _ => MessageBody.file(
        fileName: fileName,
        mimeType: mimeType,
        sizeBytes: sizeBytes,
        attachmentId: attachmentId,
        sha256: sha256Hex,
        localPath: localPath,
      ),
    };

    final wireBody = MessageMediaCodec.encodeMediaPayload(
      attachmentId: attachmentId,
      fileName: fileName,
      mimeType: mimeType,
      sizeBytes: sizeBytes,
      sha256: sha256Hex,
    );

    final now = DateTime.now();
    final msgId = _uuid.v4();
    final clientMsgId = _uuid.v4();
    final searchText = MessageMediaCodec.searchTextForBody(body);
    final preview = MessageMediaCodec.previewTextForBody(body);
    final normalized = _rustCore.normalizeVietnameseForSearch(searchText);

    final outboxPayload = jsonEncode({
      'event': 'send_message',
      'payload': {
        'conversation_id': conversationId,
        'client_msg_id': clientMsgId,
        'kind': kind,
        'body': wireBody,
        'reply_to_id': null,
        'is_urgent': false,
      },
    });

    await _db.insertOutgoingMessageAndQueue(
      message: LocalMessagesCompanion.insert(
        id: msgId,
        conversationId: conversationId,
        clientMsgId: clientMsgId,
        senderId: senderId,
        senderName: senderName,
        seqId: const Value(0),
        kind: kind,
        bodyJson: jsonEncode(body.toJson()),
        searchText: searchText,
        searchNormalized: normalized,
        status: DeliveryStatus.sending.name,
        isUrgent: const Value(false),
        createdAt: now,
        createdAtMs: Value(now.millisecondsSinceEpoch),
      ),
      outboxItem: LocalOutboxQueueCompanion.insert(
        clientMsgId: clientMsgId,
        conversationId: conversationId,
        payloadJson: outboxPayload,
        createdAt: now,
      ),
      previewText: preview,
      timestamp: now,
      isUrgent: false,
    );

    if (accessToken != null && baseUrl != null) {
      try {
        await _rustCore.wsSendEvent(outboxPayload);
      } catch (_) {
        if (liveApi != null) {
          try {
            final serverMsg = await liveApi.sendMessageHttp(
              baseUrl: baseUrl,
              accessToken: accessToken,
              conversationId: conversationId,
              clientMsgId: clientMsgId,
              kind: kind,
              body: wireBody,
            );
            await _db.markMessageAck(
              clientMsgId: clientMsgId,
              seqId: serverMsg.seqId,
              serverCreatedAt: serverMsg.createdAt,
            );
            await _db.removeOutboxItem(clientMsgId);
          } catch (_) {}
        }
      }
    }
  }

  Future<List<ChatMessage>> searchMessages(String query) async {
    final normalized = _rustCore.normalizeVietnameseForSearch(query);
    if (normalized.isEmpty) return const [];
    final rows = await _db.searchMessagesFts(normalized);
    return rows.map(_mapMessage).toList();
  }

  /// Seeds sample hospital departments & rooms for local Windows UI preview.
  Future<void> seedDemoHospitalDataIfEmpty() async {
    final existing = await _db.select(_db.localConversations).get();
    if (existing.isNotEmpty) return;

    final now = DateTime.now();
    await _db.batch((batch) {
      batch.insertAll(_db.localDepartments, [
        LocalDepartmentsCompanion.insert(
          id: 'dept-bgd',
          code: 'BGD',
          name: 'Ban Giám đốc',
          sortOrder: const Value(0),
          unitType: const Value('board'),
          description: const Value('Ban lãnh đạo bệnh viện'),
        ),
        LocalDepartmentsCompanion.insert(
          id: 'dept-cc',
          parentId: const Value('dept-bgd'),
          code: 'CC',
          name: 'Khoa Cấp cứu',
          sortOrder: const Value(1),
          unitType: const Value('khoa'),
          description: const Value('Tiếp nhận và xử trí cấp cứu 24/7'),
        ),
        LocalDepartmentsCompanion.insert(
          id: 'dept-noi',
          parentId: const Value('dept-bgd'),
          code: 'NOI',
          name: 'Khoa Nội Tổng hợp',
          sortOrder: const Value(2),
          unitType: const Value('khoa'),
          description: const Value('Điều trị nội khoa tổng hợp'),
        ),
        LocalDepartmentsCompanion.insert(
          id: 'dept-cntt',
          parentId: const Value('dept-bgd'),
          code: 'CNTT',
          name: 'Phòng Công nghệ Thông tin',
          sortOrder: const Value(3),
          unitType: const Value('phong'),
          description: const Value('Quản trị hạ tầng LAN và bảo mật'),
        ),
        LocalDepartmentsCompanion.insert(
          id: 'dept-ttxn',
          parentId: const Value('dept-bgd'),
          code: 'TTXN',
          name: 'Trung tâm Xét nghiệm',
          sortOrder: const Value(4),
          unitType: const Value('trung_tam'),
          description: const Value('Xét nghiệm huyết học, sinh hóa và vi sinh'),
        ),
      ]);

      batch.insertAll(_db.localUsers, [
        LocalUsersCompanion.insert(
          id: 'u-bs-1',
          employeeCode: 'BS0012',
          fullName: 'BS. Nguyễn Lan Anh',
          fullNameNormalized: _rustCore.normalizeVietnameseForSearch(
            'BS. Nguyễn Lan Anh',
          ),
          title: const Value('Phó trưởng khoa Cấp cứu'),
          departmentId: 'dept-cc',
          role: UserRole.departmentHead.name,
          presence: Value(PresenceStatus.onDuty.name),
          positionId: const Value('00000000-0000-4000-8000-000000000004'),
          positionName: const Value('Phó khoa / phòng / trung tâm'),
        ),
        LocalUsersCompanion.insert(
          id: 'u-bs-2',
          employeeCode: 'BS0042',
          fullName: 'BS.CKII Trần Minh Quân',
          fullNameNormalized: _rustCore.normalizeVietnameseForSearch(
            'BS.CKII Trần Minh Quân',
          ),
          title: const Value('Bác sĩ Nội tổng hợp'),
          departmentId: 'dept-noi',
          role: UserRole.doctor.name,
          presence: Value(PresenceStatus.online.name),
          positionId: const Value('00000000-0000-4000-8000-000000000006'),
          positionName: const Value('Bác sĩ'),
        ),
        LocalUsersCompanion.insert(
          id: 'u-dd-1',
          employeeCode: 'DD0108',
          fullName: 'ĐD. Lê Hoàng Nam',
          fullNameNormalized: _rustCore.normalizeVietnameseForSearch(
            'ĐD. Lê Hoàng Nam',
          ),
          title: const Value('Điều dưỡng trưởng'),
          departmentId: 'dept-noi',
          role: UserRole.nurse.name,
          presence: Value(PresenceStatus.online.name),
          positionId: const Value('00000000-0000-4000-8000-000000000005'),
          positionName: const Value('Điều dưỡng trưởng'),
        ),
        LocalUsersCompanion.insert(
          id: 'u-it-1',
          employeeCode: 'ADMIN001',
          fullName: 'Quản trị viên CNTT',
          fullNameNormalized: _rustCore.normalizeVietnameseForSearch(
            'Quản trị viên CNTT',
          ),
          title: const Value('Trưởng phòng CNTT'),
          departmentId: 'dept-cntt',
          role: UserRole.admin.name,
          presence: Value(PresenceStatus.online.name),
          positionId: const Value('00000000-0000-4000-8000-000000000001'),
          positionName: const Value('Quản trị viên CNTT'),
        ),
      ]);

      batch.insertAll(_db.localConversations, [
        LocalConversationsCompanion.insert(
          id: 'conv-cc-team',
          type: ConversationType.department.name,
          title: 'Khoa Cấp cứu — Trực 24/7',
          departmentId: const Value('dept-cc'),
          pinned: const Value(true),
          unreadCount: const Value(2),
          hasUrgentUnread: const Value(true),
          lastMessagePreview: const Value(
            '[KHẨN] Hội chẩn ca đột quỵ phòng 302',
          ),
          lastMessageAt: Value(now.subtract(const Duration(minutes: 4))),
        ),
        LocalConversationsCompanion.insert(
          id: 'conv-noi-giao-ban',
          type: ConversationType.group.name,
          title: 'Giao ban Khoa Nội Tổng hợp',
          departmentId: const Value('dept-noi'),
          unreadCount: const Value(0),
          lastMessagePreview: const Value('Đã cập nhật danh sách bệnh nhân mới'),
          lastMessageAt: Value(now.subtract(const Duration(minutes: 28))),
        ),
        LocalConversationsCompanion.insert(
          id: 'conv-direct-e2ee',
          type: ConversationType.secretE2ee.name,
          title: 'BS.CKII Trần Minh Quân (Bí mật)',
          peerUserId: const Value('u-bs-2'),
          isE2ee: const Value(true),
          unreadCount: const Value(0),
          lastMessagePreview: const Value('Đã trao đổi phương án điều trị'),
          lastMessageAt: Value(now.subtract(const Duration(hours: 2))),
        ),
      ]);
    });

    final seedMessages = [
      (
        id: 'seed-msg-1',
        convId: 'conv-cc-team',
        clientId: 'seed-c-1',
        senderId: 'u-bs-1',
        senderName: 'BS. Nguyễn Lan Anh',
        text: 'Hội chẩn ca đột quỵ phòng 302, mời kíp trực CT hỗ trợ ngay.',
        urgent: true,
        at: now.subtract(const Duration(minutes: 4)),
      ),
      (
        id: 'seed-msg-2',
        convId: 'conv-noi-giao-ban',
        clientId: 'seed-c-2',
        senderId: 'u-dd-1',
        senderName: 'ĐD. Lê Hoàng Nam',
        text: 'Đã cập nhật danh sách bệnh nhân mới sáng nay lên hệ thống nội bộ.',
        urgent: false,
        at: now.subtract(const Duration(minutes: 28)),
      ),
    ];

    final nextSeqByConv = <String, int>{};
    for (final m in seedMessages) {
      final seq = (nextSeqByConv[m.convId] ?? 0) + 1;
      nextSeqByConv[m.convId] = seq;
      final body = m.urgent
          ? MessageBody.urgentAlert(text: m.text)
          : MessageBody.text(text: m.text);
      final normalized = _rustCore.normalizeVietnameseForSearch(m.text);
      await _db
          .into(_db.localMessages)
          .insert(
            LocalMessagesCompanion.insert(
              id: m.id,
              conversationId: m.convId,
              clientMsgId: m.clientId,
              senderId: m.senderId,
              senderName: m.senderName,
              seqId: Value(seq),
              kind: m.urgent ? 'urgent_alert' : 'text',
              bodyJson: jsonEncode(body.toJson()),
              searchText: m.text,
              searchNormalized: normalized,
              status: DeliveryStatus.delivered.name,
              isUrgent: Value(m.urgent),
              createdAt: m.at,
              createdAtMs: Value(m.at.millisecondsSinceEpoch),
            ),
          );
      await _db.indexMessageForSearch(
        messageId: m.id,
        conversationId: m.convId,
        normalizedText: normalized,
      );
    }
  }

  Conversation _mapConversation(LocalConversation row) {
    final type = ConversationType.values.firstWhere(
      (v) => v.name == row.type,
      orElse: () => ConversationType.direct,
    );
    return Conversation(
      id: row.id,
      type: type,
      title: row.title,
      departmentId: row.departmentId,
      peerUserId: row.peerUserId,
      isE2ee: row.isE2ee,
      lastSeqId: row.lastSeqId,
      unreadCount: row.unreadCount,
      pinned: row.pinned,
      hasUrgentUnread: row.hasUrgentUnread,
      lastMessagePreview: row.lastMessagePreview,
      lastMessageAt: row.lastMessageAt,
    );
  }

  ChatMessage _mapMessage(LocalMessage row) {
    final decoded = jsonDecode(row.bodyJson) as Map<String, dynamic>;
    final status = DeliveryStatus.values.firstWhere(
      (v) => v.name == row.status,
      orElse: () => DeliveryStatus.sent,
    );
    return ChatMessage(
      id: row.id,
      conversationId: row.conversationId,
      clientMsgId: row.clientMsgId,
      senderId: row.senderId,
      senderName: row.senderName,
      seqId: row.seqId,
      body: MessageBody.fromJson(decoded),
      status: status,
      createdAt: row.createdAtMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(
              row.createdAtMs,
              isUtc: true,
            ).toLocal()
          : row.createdAt.toLocal(),
      replyToId: row.replyToId,
      isUrgent: row.isUrgent,
    );
  }
}
