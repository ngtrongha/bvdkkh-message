import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hospital_chat/core/services/app_storage_paths.dart';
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

  test('unreadCount increments for incoming message in inactive room and resets on read',
      () async {
    await repo.seedDemoHospitalDataIfEmpty();
    final sync = RealtimeSyncService(
      database: db,
      rustCore: const DartFallbackRustCoreService(),
    );
    sync.currentUserIdProvider = () => 'u-me';
    sync.activeConversationIdProvider = () => 'conv-cc-team';

    final before = (await repo.watchConversations().first)
        .firstWhere((c) => c.id == 'conv-noi-giao-ban');
    final initialUnread = before.unreadCount;

    await sync.handleIncomingJsonForTesting(
      '{"event":"new_message","payload":{"id":"unread-msg-1","conversation_id":"conv-noi-giao-ban","client_msg_id":"cm-unread-1","sender_id":"u-bs-1","sender_name":"BS. Lan","seq_id":999,"kind":"text","body":"Cập nhật ca trực","is_urgent":false,"created_at":"2026-12-25T10:00:00Z"}}',
    );
    final after = (await repo.watchConversations().first)
        .firstWhere((c) => c.id == 'conv-noi-giao-ban');
    expect(after.unreadCount, initialUnread + 1);

    await repo.markConversationRead('conv-noi-giao-ban');
    final reset = (await repo.watchConversations().first)
        .firstWhere((c) => c.id == 'conv-noi-giao-ban');
    expect(reset.unreadCount, 0);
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

  test('shift logout wipe scrubs sensitive bytes from SQLite disk file and WAL',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('bvdkkh_wipe_test_');
    final dbFile = File('${tempDir.path}${Platform.pathSeparator}chat.db');
    final diskDb = openHospitalDatabase(databaseFileOverride: dbFile);
    final diskRepo = ChatRepository(
      database: diskDb,
      preferences: MemoryAppPreferences(),
      rustCore: const DartFallbackRustCoreService(),
    );

    try {
      await diskRepo.seedDemoHospitalDataIfEmpty();
      const secret = 'BENH_NHAN_SECRET_999';
      await diskRepo.sendTextMessage(
        conversationId: 'conv-cc-team',
        senderId: 'u-me',
        senderName: 'BS. A',
        text: 'Thong tin mat $secret',
      );
      await diskDb.wipeAllForShiftLogout();
      expect(await diskRepo.watchConversations().first, isEmpty);
      expect(await diskRepo.searchMessages('BENH_NHAN_SECRET_999'), isEmpty);
      await diskDb.close();

      final needle = utf8.encode(secret);
      for (final suffix in ['', '-wal']) {
        final f = File('${dbFile.path}$suffix');
        if (!await f.exists()) continue;
        final bytes = await f.readAsBytes();
        var found = false;
        for (var i = 0; i <= bytes.length - needle.length; i++) {
          var match = true;
          for (var j = 0; j < needle.length; j++) {
            if (bytes[i + j] != needle[j]) {
              match = false;
              break;
            }
          }
          if (match) {
            found = true;
            break;
          }
        }
        expect(found, isFalse, reason: 'Sensitive text remained in ${f.path}');
      }
    } finally {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  test('pruneOldCacheFiles removes only expired files in cache and updates dirs',
      () async {
    final tempRoot = await Directory.systemTemp.createTemp('bvdkkh_prune_test_');
    AppStoragePaths.debugOverrideRootPath = tempRoot.path;
    try {
      final mediaDir = await AppStoragePaths.mediaCacheDir();
      final updatesDir = await AppStoragePaths.updatesDir();
      final oldMedia = File('${mediaDir.path}${Platform.pathSeparator}old.bin');
      final newMedia = File('${mediaDir.path}${Platform.pathSeparator}new.bin');
      final oldUpdate =
          File('${updatesDir.path}${Platform.pathSeparator}old.exe');
      await oldMedia.writeAsString('old');
      await newMedia.writeAsString('new');
      await oldUpdate.writeAsString('old-installer');

      final now = DateTime.now();
      await oldMedia.setLastModified(now.subtract(const Duration(days: 10)));
      await oldUpdate.setLastModified(now.subtract(const Duration(days: 9)));
      await newMedia.setLastModified(now.subtract(const Duration(days: 1)));

      final removed = await AppStoragePaths.pruneOldCacheFiles(now: now);
      expect(removed, 2);
      expect(await oldMedia.exists(), isFalse);
      expect(await oldUpdate.exists(), isFalse);
      expect(await newMedia.exists(), isTrue);
    } finally {
      AppStoragePaths.resetCache();
      try {
        await tempRoot.delete(recursive: true);
      } catch (_) {}
    }
  });
}
