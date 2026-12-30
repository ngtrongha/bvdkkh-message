import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hospital_chat/core/services/avatar_picker_service.dart';
import 'package:hospital_chat/core/theme/app_theme.dart';
import 'package:hospital_chat/domain/models/message.dart';
import 'package:hospital_chat/domain/models/message_media_codec.dart';
import 'package:hospital_chat/features/call/providers/call_providers.dart';
import 'package:hospital_chat/data/local/db/app_database.dart';
import 'package:hospital_chat/data/local/preferences/app_preferences.dart';
import 'package:hospital_chat/data/remote/rust_core_service.dart';
import 'package:hospital_chat/features/auth/providers/auth_providers.dart';
import 'package:hospital_chat/features/bootstrap/presentation/splash_loading_screen.dart';
import 'package:hospital_chat/features/chat/providers/chat_providers.dart';
import 'package:hospital_chat/main.dart';

void main() {
  testWidgets('shows centralized login without Google OAuth button',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appPreferencesProvider.overrideWithValue(MemoryAppPreferences()),
        ],
        child: const HospitalChatApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('employee_code_field')), findsOneWidget);
    expect(find.byKey(const Key('password_field')), findsOneWidget);
    expect(find.textContaining('Google'), findsNothing);
    expect(find.text('Đăng nhập nhân viên'), findsOneWidget);
    expect(find.bySemanticsLabel('BVDKKH-Message logo'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Huy hiệu Bệnh viện Đa khoa Khánh Hòa'),
      findsOneWidget,
    );
  });

  testWidgets('logs in and renders Zalo-style 3-pane workspace with seeded chats',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appPreferencesProvider.overrideWithValue(MemoryAppPreferences()),
      ],
    );
    addTearDown(container.dispose);

    await tester.runAsync(() async {
      await container.read(chatRepositoryProvider).seedDemoHospitalDataIfEmpty();
      await container
          .read(authControllerProvider.notifier)
          .signInWithEmployeeCode(
            employeeCode: 'NV001',
            password: 'Password123',
          );
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HospitalChatApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Khoa Cấp cứu — Trực 24/7'), findsWidgets);
    expect(find.text('Giao ban Khoa Nội Tổng hợp'), findsOneWidget);
    expect(find.text('BS.CKII Trần Minh Quân (Bí mật)'), findsOneWidget);
  });

  testWidgets('admin sees 4 tabs including IT Provisioning, Org Directory & Calls',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appPreferencesProvider.overrideWithValue(MemoryAppPreferences()),
      ],
    );
    addTearDown(container.dispose);

    await tester.runAsync(() async {
      await container.read(chatRepositoryProvider).seedDemoHospitalDataIfEmpty();
      await container
          .read(authControllerProvider.notifier)
          .signInWithEmployeeCode(
            employeeCode: 'ADMIN001',
            password: 'Password123',
          );
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HospitalChatApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to Org Directory
    await tester.tap(find.byTooltip('Danh bạ Khoa/Phòng'));
    await tester.pumpAndSettle();
    expect(find.text('Sơ đồ Khoa / Phòng'), findsOneWidget);
    expect(find.text('BS. Nguyễn Lan Anh'), findsOneWidget);

    // Navigate to Calls & trigger incoming call overlay
    await tester.tap(find.byTooltip('Cuộc gọi nội bộ'));
    await tester.pumpAndSettle();
    expect(find.text('Cuộc gọi nội bộ (LiveKit SFU LAN)'), findsOneWidget);
    await tester.tap(find.text('Thử chuông cuộc gọi đến'));
    await tester.pumpAndSettle();
    expect(find.text('Cuộc gọi nội bộ đến'), findsOneWidget);

    // Navigate to IT Admin Provisioning portal
    await tester.tap(find.byTooltip('Quản trị & Cấp phát (IT Admin)'));
    await tester.pumpAndSettle();
    expect(find.text('Quản trị & Cấp phát tài khoản (IT Admin)'), findsOneWidget);
    expect(find.text('Cấp tài khoản mới'), findsOneWidget);
    expect(find.text('Khoa / Phòng / TT'), findsOneWidget);
    expect(find.text('Chức vụ & Quyền'), findsOneWidget);

    // Switch to Org Units tab & verify Khoa/Phong/Trung tam management
    await tester.tap(find.text('Khoa / Phòng / TT'));
    await tester.pumpAndSettle();
    expect(find.text('Thêm đơn vị mới'), findsOneWidget);
    expect(find.textContaining('Trung tâm Xét nghiệm'), findsOneWidget);

    // Switch to Positions & Permissions tab
    await tester.tap(find.text('Chức vụ & Quyền'));
    await tester.pumpAndSettle();
    expect(find.text('Thêm chức vụ'), findsOneWidget);
    expect(find.textContaining('Quản trị viên CNTT'), findsWidgets);
  });

  testWidgets('settings avatar picker updates and removes avatar', (tester) async {
    tester.view.physicalSize = const Size(1400, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    // 1x1 transparent PNG
    final pngBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
    );

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appPreferencesProvider.overrideWithValue(MemoryAppPreferences()),
        avatarPickerServiceProvider.overrideWithValue(
          _FakeAvatarPickerService(
            PickedAvatarFile(filename: 'me.png', bytes: pngBytes),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.runAsync(() async {
      await container.read(chatRepositoryProvider).seedDemoHospitalDataIfEmpty();
      await container
          .read(authControllerProvider.notifier)
          .signInWithEmployeeCode(
            employeeCode: 'NV001',
            password: 'Password123',
          );
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HospitalChatApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Cài đặt (Ctrl+,)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('change_avatar_button')), findsOneWidget);
    expect(find.byKey(const Key('remove_avatar_button')), findsNothing);

    await tester.tap(find.byKey(const Key('change_avatar_button')));
    await tester.pumpAndSettle();
    expect(container.read(authControllerProvider).user?.avatarVersion, 1);
    expect(find.byKey(const Key('remove_avatar_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('remove_avatar_button')));
    await tester.pumpAndSettle();
    expect(container.read(authControllerProvider).user?.avatarVersion, 0);
    expect(find.byKey(const Key('remove_avatar_button')), findsNothing);
  });

  testWidgets('settings screen persists preferences and enforces quick-lock PIN',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final prefs = MemoryAppPreferences();

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    await tester.runAsync(() async {
      await container.read(chatRepositoryProvider).seedDemoHospitalDataIfEmpty();
      await container
          .read(authControllerProvider.notifier)
          .signInWithEmployeeCode(
            employeeCode: 'NV001',
            password: 'Password123',
          );
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HospitalChatApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Open Settings via left navigation rail
    await tester.tap(find.byTooltip('Cài đặt (Ctrl+,)'));
    await tester.pumpAndSettle();
    expect(find.text('Hồ sơ & Ca trực'), findsWidgets);
    expect(find.text('Giao diện & Tin nhắn'), findsOneWidget);
    expect(find.text('Thông báo & Khẩn cấp'), findsOneWidget);
    expect(find.text('Âm thanh & Cuộc gọi'), findsOneWidget);
    expect(find.text('Bảo mật & Khóa nhanh'), findsOneWidget);
    expect(find.text('Mạng LAN & Lưu trữ'), findsOneWidget);

    // Appearance: switch to Dark mode and 115% message font scale
    await tester.tap(find.text('Giao diện & Tin nhắn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('115%'));
    await tester.pumpAndSettle();
    expect(prefs.themeModeName, 'dark');
    expect(prefs.messageFontScale, closeTo(1.15, 0.001));

    // Notifications: toggle hide message preview (default true -> false)
    await tester.tap(find.text('Thông báo & Khẩn cấp'));
    await tester.pumpAndSettle();
    expect(prefs.hideMessagePreview, isTrue);
    await tester.tap(find.byKey(const Key('hide_preview_switch')));
    await tester.pumpAndSettle();
    expect(prefs.hideMessagePreview, isFalse);

    // Security: enable quick-lock PIN via dialog
    await tester.tap(find.text('Bảo mật & Khóa nhanh'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_lock_pin_switch')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('pin_input_field')), '1234');
    await tester.enterText(find.byKey(const Key('pin_confirm_field')), '1234');
    await tester.tap(find.text('Lưu mã PIN'));
    await tester.pumpAndSettle();
    expect(prefs.quickLockPinEnabled, isTrue);
    expect(prefs.quickLockPin, startsWith('sha256:'));
    expect(prefs.verifyQuickLockPin('1234'), isTrue);
    expect(prefs.verifyQuickLockPin('9999'), isFalse);

    // Lock workspace immediately
    await tester.ensureVisible(find.text('Khóa nhanh ngay (Ctrl+L)'));
    await tester.tap(find.text('Khóa nhanh ngay (Ctrl+L)'));
    await tester.pumpAndSettle();
    expect(find.text('Ứng dụng đang khóa nhanh'), findsOneWidget);

    // Wrong PIN stays locked and displays inline error
    await tester.enterText(find.byKey(const Key('unlock_pin_field')), '9999');
    await tester.tap(find.text('Mở khóa'));
    await tester.pumpAndSettle();
    expect(find.text('Ứng dụng đang khóa nhanh'), findsOneWidget);
    expect(
      find.text('Mã PIN chưa chính xác. Vui lòng thử lại.'),
      findsOneWidget,
    );

    // Correct PIN unlocks workspace back to Settings
    await tester.enterText(find.byKey(const Key('unlock_pin_field')), '1234');
    await tester.tap(find.text('Mở khóa'));
    await tester.pumpAndSettle();
    expect(find.text('Ứng dụng đang khóa nhanh'), findsNothing);
    expect(find.text('Bảo mật & Khóa nhanh'), findsWidgets);
  });

  testWidgets('bootstrap app renders splash loading progress then transitions to login',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final gate = Completer<BootstrapBundle>();

    await tester.pumpWidget(
      HospitalBootstrapApp(
        completionDelay: Duration.zero,
        bootstrapRunner: (onProgress) async {
          onProgress(
            0.55,
            const [
              BootstrapStep(
                title: 'Khởi tạo giao diện và cấu hình hệ thống',
                state: BootstrapStepState.done,
              ),
              BootstrapStep(
                title: 'Nạp lõi mật mã & truyền tải Rust (client_core.dll)',
                detail: 'client_core ok',
                state: BootstrapStepState.running,
              ),
            ],
            'Đang nạp lõi mật mã & truyền tải Rust...',
          );
          return gate.future;
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('BVDKKH-Message'), findsOneWidget);
    expect(find.text('55%'), findsOneWidget);
    expect(find.text('Đang nạp lõi mật mã & truyền tải Rust...'), findsOneWidget);
    expect(find.text('client_core ok'), findsOneWidget);

    gate.complete(
      BootstrapBundle(
        preferences: MemoryAppPreferences(),
        rustCore: const DartFallbackRustCoreService(),
        database: db,
        serverReachable: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Đăng nhập nhân viên'), findsOneWidget);
  });

  testWidgets(
      'default bootstrap runner executes all 5 stages without errors and opens login',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      HospitalBootstrapApp(
        openPreferences: () async => MemoryAppPreferences(),
        initRustCore: () async => const DartFallbackRustCoreService(),
        openDatabase: () => db,
        checkServerHealth: (_, _) async => true,
        stepDelay: Duration.zero,
        completionDelay: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Khởi động gặp sự cố'), findsNothing);
    expect(find.text('Đăng nhập nhân viên'), findsOneWidget);
  });

  testWidgets('dark mode uses ink-graphite palette cleanly across all modules',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final prefs = MemoryAppPreferences();
    await prefs.setThemeModeName('dark');

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    await tester.runAsync(() async {
      await container.read(chatRepositoryProvider).seedDemoHospitalDataIfEmpty();
      await container
          .read(authControllerProvider.notifier)
          .signInWithEmployeeCode(
            employeeCode: 'ADMIN001',
            password: 'Password123',
          );
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HospitalChatApp(),
      ),
    );
    await tester.pumpAndSettle();

    final chatContext = tester.element(find.text('Khoa Cấp cứu — Trực 24/7').first);
    expect(chatContext.palette.canvas, const Color(0xFF0D1117));
    expect(chatContext.palette.surface, const Color(0xFF141A24));

    await tester.tap(find.byTooltip('Danh bạ Khoa/Phòng'));
    await tester.pumpAndSettle();
    expect(find.text('Danh bạ nhân viên nội bộ'), findsOneWidget);

    await tester.tap(find.byTooltip('Cuộc gọi nội bộ'));
    await tester.pumpAndSettle();
    expect(find.text('Cuộc gọi nội bộ (LiveKit SFU LAN)'), findsOneWidget);

    await tester.tap(find.byTooltip('Quản trị & Cấp phát (IT Admin)'));
    await tester.pumpAndSettle();
    expect(find.text('Quản trị & Cấp phát tài khoản (IT Admin)'), findsOneWidget);

    await tester.tap(find.byTooltip('Cài đặt (Ctrl+,)'));
    await tester.pumpAndSettle();
    expect(find.text('Hồ sơ & Ca trực'), findsWidgets);
  });

  test('media codec and LiveKit URL resolver behave accurately', () {
    final encoded = MessageMediaCodec.encodeMediaPayload(
      attachmentId: 'att-123',
      fileName: 'xq_nguc.png',
      mimeType: 'image/png',
      sizeBytes: 2048,
      sha256: 'abc123',
    );
    final img = MessageMediaCodec.decodeFromWire(
      kind: 'image',
      rawBody: encoded,
      isUrgent: false,
    );
    expect(img, isA<ImageMessageBody>());
    expect((img as ImageMessageBody).attachmentId, 'att-123');
    expect(img.fileName, 'xq_nguc.png');
    expect(MessageMediaCodec.previewTextForBody(img), '[Hình ảnh] xq_nguc.png');

    final voiceEncoded = MessageMediaCodec.encodeMediaPayload(
      attachmentId: 'att-v1',
      fileName: 'voice.wav',
      mimeType: 'audio/wav',
      sizeBytes: 4096,
      durationSeconds: 12,
    );
    final voice = MessageMediaCodec.decodeFromWire(
      kind: 'voice',
      rawBody: voiceEncoded,
      isUrgent: false,
    );
    expect(voice, isA<VoiceMessageBody>());
    expect((voice as VoiceMessageBody).durationSeconds, 12);
    expect(
      MessageMediaCodec.previewTextForBody(voice),
      '[Tin nhắn thoại] 00:12',
    );

    expect(
      CallController.resolveLiveKitUrl(
        'wss://chat.bvdkkh.local/livekit',
        'http://127.0.0.1:8080',
      ),
      'ws://127.0.0.1:7880',
    );
    expect(
      CallController.resolveLiveKitUrl(
        'wss://chat.bvdkkh.local/livekit',
        'https://chat.bvdkkh.local',
      ),
      'wss://chat.bvdkkh.local/livekit',
    );
    expect(
      CallController.resolveLiveKitUrl(
        'wss://chat.bvdkkh.local/livekit',
        'https://10.0.2.251',
      ),
      'wss://10.0.2.251/livekit',
    );
  });
}

final class _FakeAvatarPickerService implements AvatarPickerService {
  const _FakeAvatarPickerService(this._file);

  final PickedAvatarFile _file;

  @override
  Future<PickedAvatarFile?> pickImage() async => _file;
}
