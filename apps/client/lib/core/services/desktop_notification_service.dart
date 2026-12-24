import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../features/settings/providers/settings_providers.dart';
import 'sound_alert_service.dart';

/// Native desktop notification wrapper using `flutter_local_notifications`
/// (Windows Toast via C++/WinRT). Safely no-ops in headless tests.
class DesktopNotificationService {
  DesktopNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  int _nextId = 1;

  void Function(String? payload)? onNotificationTapped;

  Future<void> initialize() async {
    if (_initialized) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) {
      _initialized = true;
      return;
    }
    try {
      const windowsSettings = WindowsInitializationSettings(
        appName: 'BVDKKH-Message',
        appUserModelId: 'vn.bvdkkh.message',
        guid: 'a8e51789-4c23-4b92-9f41-7e83d5b2019c',
        groupName: 'bvdkkh_message',
      );
      const settings = InitializationSettings(windows: windowsSettings);
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          onNotificationTapped?.call(response.payload);
        },
      );
      _initialized = true;
    } catch (_) {
      // Safe fallback in headless tests / environments lacking toast runtime
    }
  }

  Future<void> showMessageNotification({
    required AppSettings settings,
    required String senderName,
    required String roomTitle,
    required String preview,
    required bool isUrgent,
    String? conversationId,
  }) async {
    if (!settings.desktopNotificationsEnabled) return;
    if (SoundAlertService.isWithinQuietHours(settings) &&
        !(isUrgent && settings.urgentBypassMute)) {
      return;
    }
    await initialize();
    if (!_initialized) return;

    final body = settings.hideMessagePreview
        ? (isUrgent
              ? 'Cảnh báo hội chẩn khẩn cấp mới'
              : 'Tin nhắn nội bộ mới')
        : preview;
    final title = isUrgent ? '[KHẨN] $roomTitle' : '$senderName • $roomTitle';

    try {
      await _plugin.show(
        id: _nextId++,
        title: title,
        body: body,
        payload: conversationId == null ? null : 'conv:$conversationId',
        notificationDetails: NotificationDetails(
          windows: WindowsNotificationDetails(
            scenario: isUrgent ? WindowsNotificationScenario.urgent : null,
            duration: isUrgent
                ? WindowsNotificationDuration.long
                : WindowsNotificationDuration.short,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> showIncomingCallNotification({
    required AppSettings settings,
    required String callerName,
    required bool isVideo,
    required String callId,
  }) async {
    if (!settings.desktopNotificationsEnabled) return;
    await initialize();
    if (!_initialized) return;

    try {
      await _plugin.show(
        id: _nextId++,
        title: isVideo ? 'Cuộc gọi video nội bộ đến' : 'Cuộc gọi thoại nội bộ đến',
        body: callerName,
        payload: 'call:$callId',
        notificationDetails: const NotificationDetails(
          windows: WindowsNotificationDetails(
            scenario: WindowsNotificationScenario.incomingCall,
            duration: WindowsNotificationDuration.long,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> showUpdateReadyNotification({
    required AppSettings settings,
    required String version,
  }) async {
    if (!settings.desktopNotificationsEnabled) return;
    await initialize();
    if (!_initialized) return;
    try {
      await _plugin.show(
        id: _nextId++,
        title: 'Đã sẵn sàng cập nhật BVDKKH-Message',
        body:
            'Phiên bản v$version đã tải xong và xác minh SHA-256. Nhấn để cài đặt & khởi động lại.',
        payload: 'update:$version',
        notificationDetails: const NotificationDetails(
          windows: WindowsNotificationDetails(
            duration: WindowsNotificationDuration.long,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> showTestNotification(AppSettings settings) async {
    await initialize();
    if (!_initialized) return;
    try {
      await _plugin.show(
        id: _nextId++,
        title: 'BVDKKH-Message',
        body: 'Thông báo desktop Windows đang hoạt động bình thường',
        notificationDetails: const NotificationDetails(
          windows: WindowsNotificationDetails(
            duration: WindowsNotificationDuration.short,
          ),
        ),
      );
    } catch (_) {}
  }
}

final desktopNotificationServiceProvider = Provider<DesktopNotificationService>(
  (ref) => DesktopNotificationService(),
);
