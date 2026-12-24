import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hospital_chat/data/local/db/app_database.dart';
import 'package:hospital_chat/data/local/preferences/app_preferences.dart';
import 'package:hospital_chat/data/remote/realtime_sync_service.dart';
import 'package:hospital_chat/data/remote/rust_core_service.dart';
import 'package:hospital_chat/data/repositories/chat_repository.dart';
import 'package:hospital_chat/domain/models/message.dart';
import 'package:hospital_chat/domain/models/staff_user.dart';

void main() {
  late AppDatabase db;
  late MemoryAppPreferences prefs;
  late ChatRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    prefs = MemoryAppPreferences();
    repo = ChatRepository(
      database: db,
      preferences: prefs,
      rustCore: const DartFallbackRustCoreService(),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('offline send writes message, outbox queue, and FTS5 index atomically',
      () async {
    await repo.seedDemoHospitalDataIfEmpty();

    await repo.sendTextMessage(
      conversationId: 'conv-cc-team',
      senderId: 'u-me',
      senderName: 'BS. Trần A',
      text: 'Đề nghị hội chẩn gấp bệnh nhân phòng 405',
      isUrgent: true,
    );

    final messages = await repo.watchMessages('conv-cc-team').first;
    expect(messages.length, 2);
    expect(messages.last.status, DeliveryStatus.sending);
    expect(messages.last.isUrgent, isTrue);

    final kindLabel = switch (messages.last.body) {
      UrgentAlertMessageBody(:final text) => 'urgent:$text',
      TextMessageBody(:final text) => 'text:$text',
      ImageMessageBody() => 'image',
      FileMessageBody() => 'file',
      VoiceMessageBody() => 'voice',
      RecalledMessageBody() => 'recalled',
    };
    expect(kindLabel, startsWith('urgent:Đề nghị hội chẩn'));

    final outbox = await db.getPendingOutbox();
    expect(outbox.length, 1);
    expect(outbox.first.clientMsgId, messages.last.clientMsgId);

    // Accent-insensitive Vietnamese FTS5 search
    final searchHits = await repo.searchMessages('hoi chan dot quy');
    expect(searchHits.length, 1);
    expect(searchHits.first.id, 'seed-msg-1');

    // Draft cleared after send
    expect(prefs.getDraft('conv-cc-team'), isEmpty);

    // Ack updates seq_id and status, clears outbox
    await db.markMessageAck(clientMsgId: messages.last.clientMsgId, seqId: 42);
    await db.removeOutboxItem(messages.last.clientMsgId);
    final acked = await repo.watchMessages('conv-cc-team').first;
    expect(acked.last.seqId, 42);
    expect(acked.last.status, DeliveryStatus.sent);
    expect(await db.getPendingOutbox(), isEmpty);

    // Recall replaces body and removes from FTS5 index
    await repo.recallMessage(acked.last.id);
    final afterRecall = await repo.watchMessages('conv-cc-team').first;
    expect(afterRecall.last.body, isA<RecalledMessageBody>());

    // Shift-change wipe clears all local data & FTS5
    await repo.wipeForShiftLogout();
    expect(await repo.watchConversations().first, isEmpty);
    expect(await repo.searchMessages('hoi chan'), isEmpty);
  });

  test('realtime sync applies presence_snapshot, presence_update, and avatar_updated',
      () async {
    await repo.seedDemoHospitalDataIfEmpty();

    final sync = RealtimeSyncService(
      database: db,
      rustCore: const DartFallbackRustCoreService(),
    );

    await sync.handleIncomingJsonForTesting(
      '{"event":"presence_snapshot","payload":{"statuses":[{"user_id":"u-bs-1","presence":"busy"}]}}',
    );
    var users = await repo.watchUsers().first;
    expect(
      users.firstWhere((u) => u.id == 'u-bs-1').presence,
      PresenceStatus.busy,
    );
    expect(
      users.firstWhere((u) => u.id == 'u-bs-2').presence,
      PresenceStatus.offline,
    );

    await sync.handleIncomingJsonForTesting(
      '{"event":"presence_update","payload":{"user_id":"u-bs-2","presence":"on_duty"}}',
    );
    await sync.handleIncomingJsonForTesting(
      '{"event":"avatar_updated","payload":{"user_id":"u-bs-2","avatar_version":5}}',
    );
    users = await repo.watchUsers().first;
    final bs2 = users.firstWhere((u) => u.id == 'u-bs-2');
    expect(bs2.presence, PresenceStatus.onDuty);
    expect(bs2.avatarVersion, 5);
  });

  test('normalizes Vietnamese diacritics including d-stroke', () {
    const core = DartFallbackRustCoreService();
    expect(
      core.normalizeVietnameseForSearch('Đặng Thị Ánh Tuyết - Khoa Cấp Cứu'),
      'dang thi anh tuyet khoa cap cuu',
    );
  });

  test('orders messages deterministically by seq_id and millisecond timestamp',
      () async {
    await repo.seedDemoHospitalDataIfEmpty();
    final baseSec = DateTime.utc(2026, 12, 24, 8, 30, 0);

    // Insert out of order inside the exact same whole second.
    await db.upsertIncomingMessage(
      message: LocalMessagesCompanion.insert(
        id: 'ord-2',
        conversationId: 'conv-noi-giao-ban',
        clientMsgId: 'ord-c-2',
        senderId: 'u-bs-1',
        senderName: 'BS. A',
        seqId: const Value(3),
        kind: 'text',
        bodyJson: '{"runtimeType":"text","text":"thu 2"}',
        searchText: 'thu 2',
        searchNormalized: 'thu 2',
        status: 'delivered',
        createdAt: baseSec,
        createdAtMs: Value(baseSec.millisecondsSinceEpoch + 650),
      ),
      previewText: 'thu 2',
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        baseSec.millisecondsSinceEpoch + 650,
      ),
      isUrgent: false,
    );
    await db.upsertIncomingMessage(
      message: LocalMessagesCompanion.insert(
        id: 'ord-1',
        conversationId: 'conv-noi-giao-ban',
        clientMsgId: 'ord-c-1',
        senderId: 'u-bs-1',
        senderName: 'BS. A',
        seqId: const Value(2),
        kind: 'text',
        bodyJson: '{"runtimeType":"text","text":"thu 1"}',
        searchText: 'thu 1',
        searchNormalized: 'thu 1',
        status: 'delivered',
        createdAt: baseSec,
        createdAtMs: Value(baseSec.millisecondsSinceEpoch + 120),
      ),
      previewText: 'thu 1',
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        baseSec.millisecondsSinceEpoch + 120,
      ),
      isUrgent: false,
    );
    // Pending unacked message (seqId = 0) must stay at the end.
    await db.into(db.localMessages).insert(
          LocalMessagesCompanion.insert(
            id: 'ord-pending',
            conversationId: 'conv-noi-giao-ban',
            clientMsgId: 'ord-c-pending',
            senderId: 'u-me',
            senderName: 'BS. Me',
            seqId: const Value(0),
            kind: 'text',
            bodyJson: '{"runtimeType":"text","text":"dang gui"}',
            searchText: 'dang gui',
            searchNormalized: 'dang gui',
            status: 'sending',
            createdAt: baseSec,
            createdAtMs: Value(baseSec.millisecondsSinceEpoch + 900),
          ),
        );

    final ordered = await repo.watchMessages('conv-noi-giao-ban').first;
    expect(
      ordered.map((m) => m.id).toList(),
      ['seed-msg-2', 'ord-1', 'ord-2', 'ord-pending'],
    );
  });
}
