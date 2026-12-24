import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hospital_chat/core/services/client_log_service.dart';
import 'package:hospital_chat/core/theme/app_theme.dart';
import 'package:hospital_chat/features/admin/presentation/audit_log_tab.dart';
import 'package:path/path.dart' as p;

void main() {
  test('ClientLogService redacts secrets, rotates files, and exports bundle', () async {
    final tempDir = await Directory.systemTemp.createTemp('bvdkkh_client_log_');
    try {
      final logger = ClientLogService.instance;
      await logger.init(
        overrideLogsDir: tempDir,
        maxFileBytes: 220,
        retentionDays: 14,
      );

      // Write an expired log file that should be pruned on init/next rollover
      final expired = File(p.join(tempDir.path, 'client-2020-01-01.jsonl'));
      await expired.writeAsString('{"msg":"old"}\n');
      await logger.init(
        overrideLogsDir: tempDir,
        maxFileBytes: 220,
        retentionDays: 14,
      );
      expect(await expired.exists(), isFalse);

      logger.warn(
        'auth',
        'Login failed Authorization: Bearer eyJhbGciOiJFZERTQSJ9.secret.sig {"password":"SuperSecret!","refresh_token":"rt_123"}',
        requestId: 'req-abc-123',
      );
      logger.error(
        'api',
        'POST /api/v1/auth/login activation_code=ACT999999999 failed',
      );
      await logger.flush();

      final logFiles = await tempDir
          .list()
          .where((e) => e is File && e.path.endsWith('.jsonl'))
          .cast<File>()
          .toList();
      expect(logFiles.length, greaterThanOrEqualTo(2));

      final combined = (await Future.wait(logFiles.map((f) => f.readAsString())))
          .join('\n');
      expect(combined, contains('[REDACTED]'));
      expect(combined, isNot(contains('SuperSecret!')));
      expect(combined, isNot(contains('rt_123')));
      expect(combined, isNot(contains('ACT999999999')));
      expect(combined, isNot(contains('eyJhbGciOiJFZERTQSJ9')));

      final exportPath = p.join(tempDir.path, 'diag.log');
      final exported = await logger.exportDiagnosticBundle(
        exportPath,
        metadata: {'app_version': '0.1.0'},
      );
      expect(await exported.exists(), isTrue);
      final exportContent = await exported.readAsString();
      expect(exportContent, contains('BVDKKH-Message Client Diagnostic Log'));
      expect(exportContent, contains('req-abc-123'));
      expect(exportContent, isNot(contains('SuperSecret!')));
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  testWidgets('AuditLogTab renders KPIs, verifies chain, and opens detail dialog', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: AuditLogTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sự kiện 24h'), findsOneWidget);
    expect(find.text('Cảnh báo'), findsOneWidget);
    expect(find.text('Nghiêm trọng'), findsOneWidget);
    expect(find.text('Thất bại / Bị chặn'), findsOneWidget);
    expect(find.text('Đăng nhập thất bại'), findsOneWidget);

    await tester.tap(find.text('Kiểm tra toàn vẹn'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chuỗi băm SHA-256 toàn vẹn'), findsWidgets);

    await tester.tap(find.text('Đăng nhập thất bại'));
    await tester.pumpAndSettle();
    expect(find.text('Chuỗi băm SHA-256 (Tamper-Evident)'), findsOneWidget);
    expect(find.text('entry_hash'), findsOneWidget);
    expect(find.text('prev_hash'), findsOneWidget);
  });
}
