import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hospital_chat/data/local/db/app_database.dart';
import 'package:hospital_chat/data/local/preferences/app_preferences.dart';
import 'package:hospital_chat/data/remote/rust_core_service.dart';
import 'package:hospital_chat/data/repositories/chat_repository.dart';
import 'package:hospital_chat/domain/models/conversation.dart';
import 'package:hospital_chat/domain/models/staff_user.dart';
import 'package:hospital_chat/features/auth/providers/auth_providers.dart';
import 'package:hospital_chat/features/chat/providers/chat_providers.dart';
import 'package:hospital_chat/main.dart';

void main() {
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (call) async => null,
        );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          null,
        );
  });

  test('createLocalConversation reuses existing direct conversation for same peer',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = ChatRepository(
      database: db,
      preferences: MemoryAppPreferences(),
      rustCore: const DartFallbackRustCoreService(),
    );

    final id1 = await repo.createLocalConversation(
      type: ConversationType.direct,
      title: 'Phan Kim Ngân',
      peerUserId: 'peer-ngan-1',
      currentUserId: 'me-1',
    );
    final id2 = await repo.createLocalConversation(
      type: ConversationType.direct,
      title: 'Phan Kim Ngân',
      peerUserId: 'peer-ngan-1',
      currentUserId: 'me-1',
    );

    expect(id2, equals(id1));
    final all = await db.select(db.localConversations).get();
    expect(all.length, equals(1));
  });

  test('pinning a conversation moves it to the top of watchConversations',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = ChatRepository(
      database: db,
      preferences: MemoryAppPreferences(),
      rustCore: const DartFallbackRustCoreService(),
    );
    await repo.seedDemoHospitalDataIfEmpty();

    await repo.setConversationPinned('conv-cc-team', false);
    await repo.setConversationPinned('conv-direct-e2ee', true);
    final list = await repo.watchConversations().first;
    expect(list.first.id, equals('conv-direct-e2ee'));
    expect(list.first.pinned, isTrue);

    await repo.setConversationPinned('conv-direct-e2ee', false);
    final unpinned = await repo.watchConversations().first;
    expect(unpinned.firstWhere((c) => c.id == 'conv-direct-e2ee').pinned, isFalse);
  });

  testWidgets('create group dialog supports searching and selecting members',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final prefs = MemoryAppPreferences();
    final repo = ChatRepository(
      database: db,
      preferences: prefs,
      rustCore: const DartFallbackRustCoreService(),
    );
    const me = StaffUser(
      id: 'u-me',
      employeeCode: 'ADMIN001',
      fullName: 'Quản trị viên CNTT',
      title: 'Admin',
      departmentId: 'dept-cntt',
      role: UserRole.admin,
      presence: PresenceStatus.onDuty,
    );

    await tester.runAsync(() async {
      await repo.seedDemoHospitalDataIfEmpty();
    });

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appPreferencesProvider.overrideWithValue(prefs),
        initialAuthSessionProvider.overrideWithValue(
          const AuthSession(user: me, isLocked: false),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HospitalChatApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tạo nhóm / phòng mới'));
    await tester.pumpAndSettle();

    expect(find.text('Đã chọn 0 thành viên'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('create_conv_title_field')),
      'Nhóm Hội Chẩn Nội Tim Mạch',
    );
    await tester.enterText(
      find.byKey(const Key('create_conv_member_search')),
      'Lan Anh',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.pumpAndSettle();
    expect(find.text('Đã chọn 1 thành viên'), findsOneWidget);

    await tester.tap(find.byKey(const Key('create_conv_submit_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Nhóm Hội Chẩn Nội Tim Mạch'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('right-clicking conversation tile and message bubble shows context menus',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final prefs = MemoryAppPreferences();
    final repo = ChatRepository(
      database: db,
      preferences: prefs,
      rustCore: const DartFallbackRustCoreService(),
    );
    const me = StaffUser(
      id: 'u-me',
      employeeCode: 'BS001',
      fullName: 'BS. Kiểm Thử',
      title: 'Bác sĩ',
      departmentId: 'dept-cc',
      role: UserRole.doctor,
      presence: PresenceStatus.onDuty,
    );

    await tester.runAsync(() async {
      await repo.seedDemoHospitalDataIfEmpty();
    });

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appPreferencesProvider.overrideWithValue(prefs),
        initialAuthSessionProvider.overrideWithValue(
          const AuthSession(user: me, isLocked: false),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HospitalChatApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Right-click conversation tile (conv-cc-team is pinned in seed data)
    final convTile = find.text('Khoa Cấp cứu — Trực 24/7').first;
    await tester.tap(convTile, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.text('Bỏ ghim cuộc trò chuyện'), findsOneWidget);
    expect(find.text('Gọi thoại'), findsOneWidget);
    expect(find.text('Thông tin & thành viên'), findsOneWidget);

    // Dismiss menu
    await tester.tapAt(const Offset(500, 20));
    await tester.pumpAndSettle();

    // Right-click message bubble
    final msgBubble = find
        .text('Hội chẩn ca đột quỵ phòng 302, mời kíp trực CT hỗ trợ ngay.')
        .first;
    await tester.tap(msgBubble, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.text('Sao chép nội dung'), findsOneWidget);
    expect(find.text('Trả lời tin nhắn'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
