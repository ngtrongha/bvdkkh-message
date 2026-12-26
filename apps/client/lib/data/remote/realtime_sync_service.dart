import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/services/client_log_service.dart';
import '../../domain/models/message.dart';
import '../../domain/models/message_media_codec.dart';
import '../../domain/models/staff_user.dart';
import '../local/db/app_database.dart';
import 'rust_core_service.dart';

/// Bridges the Rust WebSocket event stream with Drift local storage and outbox draining.
class RealtimeSyncService {
  RealtimeSyncService({
    required AppDatabase database,
    required RustCoreService rustCore,
  }) : _db = database,
       _rustCore = rustCore;

  final AppDatabase _db;
  final RustCoreService _rustCore;
  StreamSubscription<String>? _sub;

  void Function(String reason)? onForceLogout;
  Future<String?> Function()? onWsUnauthorizedRefresh;
  void Function(Map<String, dynamic> callSignal)? onCallSignal;
  Future<void> Function()? onRefreshConversationsRequested;
  void Function(String userId, PresenceStatus presence)? onPresenceChanged;
  void Function(String userId, int avatarVersion)? onAvatarUpdated;
  void Function(ChatMessage message, String preview)? onNewMessageReceived;
  void Function(String messageId, String userId, String fullName)?
      onUrgentMessageAcked;
  String? Function()? activeConversationIdProvider;
  String? Function()? currentUserIdProvider;

  static PresenceStatus parsePresenceWire(String raw) => switch (raw) {
    'online' => PresenceStatus.online,
    'on_duty' => PresenceStatus.onDuty,
    'busy' => PresenceStatus.busy,
    _ => PresenceStatus.offline,
  };

  static String presenceToWire(PresenceStatus status) => switch (status) {
    PresenceStatus.online => 'online',
    PresenceStatus.onDuty => 'on_duty',
    PresenceStatus.busy => 'busy',
    PresenceStatus.offline => 'offline',
  };

  String toWsUrl(String httpBaseUrl) {
    final trimmed = httpBaseUrl.trim();
    final base = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    if (base.startsWith('https://')) {
      return 'wss://${base.substring('https://'.length)}/api/v1/ws';
    }
    if (base.startsWith('http://')) {
      return 'ws://${base.substring('http://'.length)}/api/v1/ws';
    }
    return 'wss://$base/api/v1/ws';
  }

  Future<void> connect({
    required String baseUrl,
    required String accessToken,
    Uint8List? pinnedCaPem,
  }) async {
    await disconnect();
    final wsUrl = toWsUrl(baseUrl);
    ClientLogService.instance.info('ws', 'Connecting WebSocket to $wsUrl');
    _sub = _rustCore
        .connectWsStream(
          wsUrl: wsUrl,
          bearerToken: accessToken,
          pinnedCaPem: pinnedCaPem,
        )
        .listen(
          handleIncomingJsonForTesting,
          onError: (Object err, StackTrace st) {
            ClientLogService.instance.error(
              'ws',
              'WebSocket stream error',
              error: err,
              stackTrace: st,
            );
          },
          onDone: () {
            ClientLogService.instance.info('ws', 'WebSocket stream closed');
          },
        );
    await drainOutbox();
  }

  Future<void> drainOutbox() async {
    final pending = await _db.getPendingOutbox();
    for (final item in pending) {
      await _rustCore.wsSendEvent(item.payloadJson);
    }
  }

  Future<void> sendPresenceUpdate(PresenceStatus status) {
    final json = jsonEncode({
      'event': 'set_presence',
      'payload': {'presence': presenceToWire(status)},
    });
    return _rustCore.wsSendEvent(json);
  }

  Future<void> sendAckRead({
    required String conversationId,
    required int lastReadSeqId,
  }) {
    if (lastReadSeqId <= 0) return Future.value();
    final json = jsonEncode({
      'event': 'ack_read',
      'payload': {
        'conversation_id': conversationId,
        'last_read_seq_id': lastReadSeqId,
      },
    });
    return _rustCore.wsSendEvent(json);
  }

  Future<void> sendCallSignal({
    required String conversationId,
    required String callId,
    required String mediaType,
    required String signal,
  }) {
    final json = jsonEncode({
      'event': 'call_signal',
      'payload': {
        'conversation_id': conversationId,
        'call_id': callId,
        'media_type': mediaType,
        'signal': signal,
      },
    });
    return _rustCore.wsSendEvent(json);
  }

  /// Exposed for unit testing WebSocket frame handling against an in-memory Drift DB.
  Future<void> handleIncomingJsonForTesting(String raw) async {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final event = decoded['event'] as String?;
      final payload = decoded['payload'] as Map<String, dynamic>?;
      if (event == null || payload == null) return;

      switch (event) {
        case 'message_ack':
          final clientMsgId = payload['client_msg_id'] as String;
          final seqId = (payload['seq_id'] as num).toInt();
          await _db.markMessageAck(clientMsgId: clientMsgId, seqId: seqId);
          await _db.removeOutboxItem(clientMsgId);
        case 'new_message':
          final msgId = payload['id'] as String;
          final convId = payload['conversation_id'] as String;
          final clientMsgId = payload['client_msg_id'] as String;
          final senderId = payload['sender_id'] as String;
          final senderName = payload['sender_name'] as String? ?? 'Nhân viên';
          final seqId = (payload['seq_id'] as num).toInt();
          final kind = payload['kind'] as String? ?? 'text';
          final rawBody = payload['body'] as String? ?? '';
          final isUrgent = payload['is_urgent'] as bool? ?? false;
          final createdAt = DateTime.parse(payload['created_at'] as String);
          final body = MessageMediaCodec.decodeFromWire(
            kind: kind,
            rawBody: rawBody,
            isUrgent: isUrgent,
          );
          final searchText = MessageMediaCodec.searchTextForBody(body);
          final preview = MessageMediaCodec.previewTextForBody(
            body,
            isUrgent: isUrgent,
          );
          final normalized = _rustCore.normalizeVietnameseForSearch(searchText);
          final existsConv = await _db.hasConversation(convId);
          final currentUid = currentUserIdProvider?.call();
          final activeConvId = activeConversationIdProvider?.call();
          final shouldIncrementUnread =
              (currentUid == null || senderId != currentUid) &&
              convId != activeConvId;
          await _db.upsertIncomingMessage(
            message: LocalMessagesCompanion.insert(
              id: msgId,
              conversationId: convId,
              clientMsgId: clientMsgId,
              senderId: senderId,
              senderName: senderName,
              seqId: Value(seqId),
              kind: kind,
              bodyJson: jsonEncode(body.toJson()),
              searchText: searchText,
              searchNormalized: normalized,
              status: DeliveryStatus.delivered.name,
              isUrgent: Value(isUrgent),
              createdAt: createdAt,
              createdAtMs: Value(createdAt.millisecondsSinceEpoch),
            ),
            previewText: preview,
            timestamp: createdAt,
            isUrgent: isUrgent,
            incrementUnread: shouldIncrementUnread,
          );
          if (!existsConv) {
            await onRefreshConversationsRequested?.call();
          }
          onNewMessageReceived?.call(
            ChatMessage(
              id: msgId,
              conversationId: convId,
              clientMsgId: clientMsgId,
              senderId: senderId,
              senderName: senderName,
              seqId: seqId,
              body: body,
              status: DeliveryStatus.delivered,
              createdAt: createdAt,
              isUrgent: isUrgent,
            ),
            preview,
          );
        case 'message_recalled':
          final msgId = payload['message_id'] as String;
          await _db.markMessageRecalled(msgId);
        case 'urgent_message_acked':
          final msgId = payload['message_id'] as String?;
          final uid = payload['user_id'] as String?;
          final name = payload['full_name'] as String? ?? 'Nhân viên';
          if (msgId != null && uid != null) {
            onUrgentMessageAcked?.call(msgId, uid, name);
          }
        case 'presence_update':
          final userId = payload['user_id'] as String;
          final rawPresence = payload['presence'] as String? ?? 'offline';
          final status = parsePresenceWire(rawPresence);
          await _db.updateUserPresence(userId, status.name);
          onPresenceChanged?.call(userId, status);
        case 'presence_snapshot':
          final rawList = payload['statuses'] as List<dynamic>? ?? const [];
          final map = <String, String>{};
          final parsedList = <(String, PresenceStatus)>[];
          for (final entry in rawList) {
            if (entry is Map<String, dynamic>) {
              final uid = entry['user_id'] as String?;
              final pres = entry['presence'] as String?;
              if (uid != null && pres != null) {
                final status = parsePresenceWire(pres);
                map[uid] = status.name;
                parsedList.add((uid, status));
              }
            }
          }
          await _db.applyPresenceSnapshot(map);
          for (final item in parsedList) {
            onPresenceChanged?.call(item.$1, item.$2);
          }
        case 'avatar_updated':
          final userId = payload['user_id'] as String;
          final avatarVersion = (payload['avatar_version'] as num?)?.toInt() ?? 0;
          await _db.updateUserAvatarVersion(userId, avatarVersion);
          onAvatarUpdated?.call(userId, avatarVersion);
        case 'call_signal_event':
          onCallSignal?.call(payload);
        case 'force_logout':
          final reason = payload['reason'] as String? ?? 'session_revoked';
          onForceLogout?.call(reason);
        case 'error':
          final code = payload['code'] as String?;
          if (code == 'ws_unauthorized') {
            final fresh = await onWsUnauthorizedRefresh?.call();
            if (fresh != null && fresh.isNotEmpty) {
              await _rustCore.wsUpdateToken(fresh);
            }
          }
        default:
          break;
      }
    } catch (err) {
      ClientLogService.instance.warn(
        'ws',
        'Ignored malformed WebSocket frame',
        error: err,
      );
    }
  }

  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    await _rustCore.wsDisconnect();
  }
}
