import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import '../../../core/services/app_storage_paths.dart';

part 'app_database.g.dart';

class LocalDepartments extends Table {
  TextColumn get id => text()();
  TextColumn get parentId => text().nullable()();
  TextColumn get code => text().unique()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get unitType => text().withDefault(const Constant('khoa'))();
  TextColumn get description => text().withDefault(const Constant(''))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalUsers extends Table {
  TextColumn get id => text()();
  TextColumn get employeeCode => text().unique()();
  TextColumn get fullName => text()();
  TextColumn get fullNameNormalized => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get departmentId => text()();
  TextColumn get role => text()();
  TextColumn get presence => text().withDefault(const Constant('offline'))();
  TextColumn get positionId => text().nullable()();
  TextColumn get positionName => text().withDefault(const Constant(''))();
  IntColumn get avatarVersion => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalConversations extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()();
  TextColumn get title => text()();
  TextColumn get departmentId => text().nullable()();
  TextColumn get peerUserId => text().nullable()();
  BoolColumn get isE2ee => boolean().withDefault(const Constant(false))();
  IntColumn get lastSeqId => integer().withDefault(const Constant(0))();
  IntColumn get unreadCount => integer().withDefault(const Constant(0))();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  BoolColumn get hasUrgentUnread =>
      boolean().withDefault(const Constant(false))();
  TextColumn get lastMessagePreview => text().nullable()();
  DateTimeColumn get lastMessageAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalMessages extends Table {
  TextColumn get id => text()();
  TextColumn get conversationId => text()();
  TextColumn get clientMsgId => text().unique()();
  TextColumn get senderId => text()();
  TextColumn get senderName => text()();
  IntColumn get seqId => integer().withDefault(const Constant(0))();
  TextColumn get kind => text()();
  TextColumn get bodyJson => text()();
  TextColumn get searchText => text()();
  TextColumn get searchNormalized => text()();
  TextColumn get status => text()();
  TextColumn get replyToId => text().nullable()();
  BoolColumn get isUrgent => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get createdAtMs => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalOutboxQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientMsgId => text().unique()();
  TextColumn get conversationId => text()();
  TextColumn get payloadJson => text()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
}

@DriftDatabase(
  tables: [
    LocalDepartments,
    LocalUsers,
    LocalConversations,
    LocalMessages,
    LocalOutboxQueue,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e, {bool isDiskBacked = true})
      : _isDiskBacked = isDiskBacked;

  AppDatabase.forTesting(super.e) : _isDiskBacked = false;

  final bool _isDiskBacked;

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_local_messages_conv_created '
        'ON local_messages(conversation_id, created_at ASC)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_local_messages_conv_order '
        'ON local_messages(conversation_id, seq_id ASC, created_at_ms ASC)',
      );
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS messages_fts USING fts5('
        'message_id UNINDEXED, conversation_id UNINDEXED, normalized_text'
        ')',
      );
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(localDepartments, localDepartments.unitType);
        await m.addColumn(localDepartments, localDepartments.description);
        await m.addColumn(localDepartments, localDepartments.isActive);
        await m.addColumn(localUsers, localUsers.positionId);
        await m.addColumn(localUsers, localUsers.positionName);
        await m.addColumn(localUsers, localUsers.avatarVersion);
        await m.addColumn(localConversations, localConversations.peerUserId);
      }
      if (from < 3) {
        await m.addColumn(localMessages, localMessages.createdAtMs);
        await customStatement(
          'UPDATE local_messages SET created_at_ms = created_at * 1000 '
          'WHERE created_at_ms = 0',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_local_messages_conv_order '
          'ON local_messages(conversation_id, seq_id ASC, created_at_ms ASC)',
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Stream<List<LocalConversation>> watchConversations() {
    return (select(localConversations)..orderBy([
          (t) => OrderingTerm(expression: t.pinned, mode: OrderingMode.desc),
          (t) => OrderingTerm(
            expression: t.lastMessageAt,
            mode: OrderingMode.desc,
          ),
        ]))
        .watch();
  }

  Stream<List<LocalMessage>> watchMessages(String conversationId) {
    return (select(localMessages)
          ..where((t) => t.conversationId.equals(conversationId))
          ..orderBy([
            (t) => OrderingTerm(
              expression: const CustomExpression<int>(
                'CASE WHEN seq_id > 0 THEN 0 ELSE 1 END',
              ),
            ),
            (t) => OrderingTerm(expression: t.seqId),
            (t) => OrderingTerm(expression: t.createdAtMs),
            (t) => OrderingTerm(expression: t.createdAt),
          ]))
        .watch();
  }

  Future<void> insertOutgoingMessageAndQueue({
    required LocalMessagesCompanion message,
    required LocalOutboxQueueCompanion outboxItem,
    required String previewText,
    required DateTime timestamp,
    required bool isUrgent,
  }) {
    return transaction(() async {
      await into(localMessages).insert(message);
      await into(localOutboxQueue).insert(outboxItem);
      await customStatement(
        'INSERT INTO messages_fts (message_id, conversation_id, normalized_text) '
        'VALUES (?, ?, ?)',
        [
          message.id.value,
          message.conversationId.value,
          message.searchNormalized.value,
        ],
      );
      await (update(
        localConversations,
      )..where((c) => c.id.equals(message.conversationId.value))).write(
        LocalConversationsCompanion(
          lastMessagePreview: Value(previewText),
          lastMessageAt: Value(timestamp),
          hasUrgentUnread: Value(isUrgent),
        ),
      );
    });
  }

  /// Indexes a message row into the SQLite FTS5 virtual table for instant offline search.
  Future<void> indexMessageForSearch({
    required String messageId,
    required String conversationId,
    required String normalizedText,
  }) async {
    await customStatement(
      'INSERT INTO messages_fts (message_id, conversation_id, normalized_text) '
      'VALUES (?, ?, ?)',
      [messageId, conversationId, normalizedText],
    );
  }

  /// Full-text search using SQLite FTS5 against accent-stripped Vietnamese tokens.
  Future<List<LocalMessage>> searchMessagesFts(
    String normalizedQuery, {
    int limit = 50,
  }) async {
    final trimmed = normalizedQuery.trim();
    if (trimmed.isEmpty) return const [];

    final tokens = trimmed
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .map((t) => '${t.replaceAll('"', '')}*')
        .join(' ');
    if (tokens.isEmpty) return const [];

    final rows = await customSelect(
      'SELECT m.* FROM local_messages m '
      'INNER JOIN messages_fts f ON f.message_id = m.id '
      'WHERE messages_fts MATCH ? '
      'ORDER BY m.created_at DESC '
      'LIMIT ?',
      variables: [Variable.withString(tokens), Variable.withInt(limit)],
      readsFrom: {localMessages},
    ).get();

    return rows.map((row) => localMessages.map(row.data)).toList();
  }

  Future<List<LocalOutboxQueueData>> getPendingOutbox() {
    return (select(
      localOutboxQueue,
    )..orderBy([(t) => OrderingTerm(expression: t.createdAt)])).get();
  }

  Stream<List<LocalDepartment>> watchDepartments() {
    return (select(localDepartments)..orderBy([
          (t) => OrderingTerm(expression: t.sortOrder),
          (t) => OrderingTerm(expression: t.name),
        ]))
        .watch();
  }

  Stream<List<LocalUser>> watchUsers() {
    return (select(
      localUsers,
    )..orderBy([(t) => OrderingTerm(expression: t.fullName)])).watch();
  }

  Future<void> markMessageAck({
    required String clientMsgId,
    required int seqId,
    DateTime? serverCreatedAt,
  }) {
    return (update(
      localMessages,
    )..where((t) => t.clientMsgId.equals(clientMsgId))).write(
      LocalMessagesCompanion(
        seqId: Value(seqId),
        status: const Value('sent'),
        createdAt: serverCreatedAt != null
            ? Value(serverCreatedAt)
            : const Value.absent(),
        createdAtMs: serverCreatedAt != null
            ? Value(serverCreatedAt.millisecondsSinceEpoch)
            : const Value.absent(),
      ),
    );
  }

  Future<void> removeOutboxItem(String clientMsgId) {
    return (delete(
      localOutboxQueue,
    )..where((t) => t.clientMsgId.equals(clientMsgId))).go();
  }

  Future<void> markMessageRecalled(String messageId) {
    return transaction(() async {
      await (update(localMessages)..where((t) => t.id.equals(messageId))).write(
        const LocalMessagesCompanion(
          kind: Value('recalled'),
          bodyJson: Value('{"runtimeType":"recalled"}'),
          searchText: Value(''),
          searchNormalized: Value(''),
        ),
      );
      await customStatement(
        'DELETE FROM messages_fts WHERE message_id = ?',
        [messageId],
      );
    });
  }

  Future<void> wipeAllForShiftLogout() async {
    await transaction(() async {
      await delete(localOutboxQueue).go();
      await delete(localMessages).go();
      await delete(localConversations).go();
      await delete(localUsers).go();
      await delete(localDepartments).go();
      await customStatement('DELETE FROM messages_fts');
    });
    // VACUUM cannot run inside a SQLite transaction; reclaim and zero freed pages on disk DBs.
    if (_isDiskBacked) {
      try {
        await customStatement('VACUUM');
      } catch (_) {}
      try {
        await customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
      } catch (_) {}
    }
  }

  Future<void> upsertDepartments(List<LocalDepartmentsCompanion> items) {
    return batch((b) {
      b.insertAllOnConflictUpdate(localDepartments, items);
    });
  }

  Future<void> replaceDepartments(List<LocalDepartmentsCompanion> items) {
    return transaction(() async {
      await delete(localDepartments).go();
      if (items.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(localDepartments, items);
        });
      }
    });
  }

  Future<void> upsertUsers(List<LocalUsersCompanion> items) {
    return batch((b) {
      b.insertAllOnConflictUpdate(localUsers, items);
    });
  }

  Future<void> replaceUsers(List<LocalUsersCompanion> items) {
    return transaction(() async {
      await delete(localUsers).go();
      if (items.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(localUsers, items);
        });
      }
    });
  }

  Future<void> updateUserPresence(String userId, String presence) {
    return (update(localUsers)..where((t) => t.id.equals(userId))).write(
      LocalUsersCompanion(presence: Value(presence)),
    );
  }

  Future<void> applyPresenceSnapshot(Map<String, String> onlinePresences) {
    return transaction(() async {
      await update(localUsers).write(
        const LocalUsersCompanion(presence: Value('offline')),
      );
      for (final entry in onlinePresences.entries) {
        await (update(localUsers)..where((t) => t.id.equals(entry.key))).write(
          LocalUsersCompanion(presence: Value(entry.value)),
        );
      }
    });
  }

  Future<void> updateUserAvatarVersion(String userId, int avatarVersion) {
    return (update(localUsers)..where((t) => t.id.equals(userId))).write(
      LocalUsersCompanion(avatarVersion: Value(avatarVersion)),
    );
  }

  Future<void> upsertConversations(List<LocalConversationsCompanion> items) {
    return batch((b) {
      b.insertAllOnConflictUpdate(localConversations, items);
    });
  }

  Future<bool> hasConversation(String id) async {
    final row = await (select(
      localConversations,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row != null;
  }

  /// Finds an existing 1-1 direct conversation with [peerUserId] (or matching
  /// [fallbackTitle] for older rows where `peer_user_id` was not backfilled).
  Future<LocalConversation?> findDirectConversationByPeer(
    String peerUserId, {
    String? fallbackTitle,
  }) async {
    final rows = await (select(localConversations)
          ..where((t) => t.type.equals('direct'))
          ..orderBy([
            (t) => OrderingTerm(
              expression: t.lastMessageAt,
              mode: OrderingMode.desc,
            ),
            (t) => OrderingTerm(
              expression: t.lastSeqId,
              mode: OrderingMode.desc,
            ),
          ]))
        .get();
    for (final row in rows) {
      if (row.peerUserId == peerUserId) {
        return row;
      }
    }
    if (fallbackTitle != null && fallbackTitle.trim().isNotEmpty) {
      final normalized = fallbackTitle.trim().toLowerCase();
      for (final row in rows) {
        if ((row.peerUserId == null || row.peerUserId!.isEmpty) &&
            row.title.trim().toLowerCase() == normalized) {
          return row;
        }
      }
    }
    return null;
  }

  Future<void> setConversationPinned(String conversationId, bool pinned) {
    return (update(localConversations)
          ..where((t) => t.id.equals(conversationId)))
        .write(LocalConversationsCompanion(pinned: Value(pinned)));
  }

  Future<void> markConversationRead(String conversationId) {
    return (update(localConversations)
          ..where((t) => t.id.equals(conversationId)))
        .write(
          const LocalConversationsCompanion(
            unreadCount: Value(0),
            hasUrgentUnread: Value(false),
          ),
        );
  }

  Future<void> deleteLocalConversation(String conversationId) {
    return transaction(() async {
      await (delete(
        localOutboxQueue,
      )..where((t) => t.conversationId.equals(conversationId))).go();
      await (delete(
        localMessages,
      )..where((t) => t.conversationId.equals(conversationId))).go();
      await customStatement(
        'DELETE FROM messages_fts WHERE conversation_id = ?',
        [conversationId],
      );
      await (delete(
        localConversations,
      )..where((t) => t.id.equals(conversationId))).go();
    });
  }

  Future<void> upsertIncomingMessage({
    required LocalMessagesCompanion message,
    required String previewText,
    required DateTime timestamp,
    required bool isUrgent,
    bool incrementUnread = false,
  }) {
    return transaction(() async {
      final existing = await (select(
        localMessages,
      )..where((t) => t.clientMsgId.equals(message.clientMsgId.value)))
          .getSingleOrNull();
      if (existing != null) {
        await (update(
          localMessages,
        )..where((t) => t.clientMsgId.equals(message.clientMsgId.value))).write(
          LocalMessagesCompanion(
            seqId: message.seqId,
            status: const Value('delivered'),
            createdAt: message.createdAt,
            createdAtMs: message.createdAtMs,
          ),
        );
      } else {
        await into(localMessages).insertOnConflictUpdate(message);
        await customStatement(
          'DELETE FROM messages_fts WHERE message_id = ?',
          [message.id.value],
        );
        await customStatement(
          'INSERT INTO messages_fts (message_id, conversation_id, normalized_text) '
          'VALUES (?, ?, ?)',
          [
            message.id.value,
            message.conversationId.value,
            message.searchNormalized.value,
          ],
        );
      }

      final existingConv = await (select(
        localConversations,
      )..where((c) => c.id.equals(message.conversationId.value)))
          .getSingleOrNull();
      final incomingSeq = message.seqId.present ? message.seqId.value : 0;
      final isNewer = existingConv == null ||
          (incomingSeq > 0 && incomingSeq >= existingConv.lastSeqId) ||
          (incomingSeq == 0 &&
              (existingConv.lastMessageAt == null ||
                  !timestamp.isBefore(existingConv.lastMessageAt!)));
      if (isNewer) {
        final nextUnread = (existing == null && incrementUnread)
            ? (existingConv?.unreadCount ?? 0) + 1
            : (existingConv?.unreadCount ?? 0);
        await (update(
          localConversations,
        )..where((c) => c.id.equals(message.conversationId.value))).write(
          LocalConversationsCompanion(
            lastSeqId: incomingSeq > 0
                ? Value(incomingSeq)
                : const Value.absent(),
            lastMessagePreview: Value(previewText),
            lastMessageAt: Value(timestamp),
            hasUrgentUnread: Value(
              (existing == null && incrementUnread && isUrgent) ||
                  (existingConv?.hasUrgentUnread ?? false),
            ),
            unreadCount: Value(nextUnread),
          ),
        );
      }
    });
  }
}

/// Opens the persistent Drift SQLite database on a background isolate.
/// For production Windows builds, swap `sqlite3_flutter_libs` for
/// `sqlite3_multiple_ciphers` and pass the key from `flutter_secure_storage`.
AppDatabase openHospitalDatabase({
  String? encryptionKey,
  File? databaseFileOverride,
}) {
  return AppDatabase(
    LazyDatabase(() async {
      final dbFile = databaseFileOverride ?? await AppStoragePaths.databaseFile();
      return NativeDatabase.createInBackground(
        dbFile,
        setup: (db) {
          if (encryptionKey != null && encryptionKey.isNotEmpty) {
            // shortcut: sqlite3_flutter_libs ignores PRAGMA key on Windows; upgrade to sqlite3 >= 3.x with sqlite3_multiple_ciphers when migrating drift.
            final escaped = encryptionKey.replaceAll("'", "''");
            db.execute("PRAGMA key = '$escaped';");
          }
          db.execute('PRAGMA journal_mode = WAL;');
          db.execute('PRAGMA secure_delete = ON;');
          db.execute('PRAGMA foreign_keys = ON;');
        },
      );
    }),
  );
}
