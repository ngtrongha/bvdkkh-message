import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hospital_chat/core/services/windows_clipboard_service.dart';
import 'package:hospital_chat/core/theme/app_theme.dart';
import 'package:hospital_chat/data/local/db/app_database.dart';
import 'package:hospital_chat/data/local/preferences/app_preferences.dart';
import 'package:hospital_chat/data/remote/rust_core_service.dart';
import 'package:hospital_chat/data/repositories/chat_repository.dart';
import 'package:hospital_chat/domain/models/staff_user.dart';
import 'package:hospital_chat/features/auth/providers/auth_providers.dart';
import 'package:hospital_chat/features/chat/providers/chat_providers.dart';
import 'package:hospital_chat/features/org/presentation/org_directory_screen.dart';

void main() {
  test('buildBmpFromDib prepends valid BMP header for 24-bit and BI_BITFIELDS DIBs',
      () {
    // 24-bit BITMAPINFOHEADER (40 bytes) + 4 bytes pixel payload
    final dib24 = Uint8List(44);
    final v24 = ByteData.sublistView(dib24);
    v24.setUint32(0, 40, Endian.little); // biSize
    v24.setInt32(4, 1, Endian.little); // width
    v24.setInt32(8, 1, Endian.little); // height
    v24.setUint16(12, 1, Endian.little); // planes
    v24.setUint16(14, 24, Endian.little); // bitCount
    v24.setUint32(16, 0, Endian.little); // BI_RGB

    final bmp24 = WindowsClipboardService.buildBmpFromDib(dib24)!;
    final b24 = ByteData.sublistView(bmp24);
    expect(bmp24[0], 0x42); // 'B'
    expect(bmp24[1], 0x4D); // 'M'
    expect(b24.getUint32(2, Endian.little), 14 + dib24.length);
    expect(b24.getUint32(10, Endian.little), 54);

    // 32-bit BI_BITFIELDS (compression = 3) adds 12 mask bytes to pixel offset
    final dibBf = Uint8List(56);
    final vBf = ByteData.sublistView(dibBf);
    vBf.setUint32(0, 40, Endian.little);
    vBf.setUint16(14, 32, Endian.little);
    vBf.setUint32(16, 3, Endian.little); // BI_BITFIELDS

    final bmpBf = WindowsClipboardService.buildBmpFromDib(dibBf)!;
    final bBf = ByteData.sublistView(bmpBf);
    expect(bBf.getUint32(10, Endian.little), 66);

    expect(WindowsClipboardService.buildBmpFromDib(Uint8List(10)), isNull);
  });

  testWidgets('OrgDirectoryScreen hides messaging/call buttons for self user',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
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

    await tester.runAsync(() async {
      await repo.seedDemoHospitalDataIfEmpty();
    });

    // Logged in as BS. Nguyễn Lan Anh (id: u-bs-1)
    const selfUser = StaffUser(
      id: 'u-bs-1',
      employeeCode: 'BS001',
      fullName: 'BS. Nguyễn Lan Anh',
      title: 'Bác sĩ Cấp cứu',
      departmentId: 'dept-cc',
      role: UserRole.doctor,
      presence: PresenceStatus.onDuty,
    );

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appPreferencesProvider.overrideWithValue(prefs),
        initialAuthSessionProvider.overrideWithValue(
          const AuthSession(user: selfUser, isLocked: false),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: OrgDirectoryScreen(onOpenChat: () {})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tài khoản của bạn'), findsOneWidget);
    // At least one other seeded user still has the message button.
    expect(find.text('Nhắn tin'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
