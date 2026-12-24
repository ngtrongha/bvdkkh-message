import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// Abstraction over the native Windows tray & startup MethodChannel so services
/// and controllers remain cleanly unit-testable without a Win32 host window.
abstract interface class DesktopSystemPlatformAdapter {
  Future<bool> setRunInBackground(bool enabled);

  Future<bool> setLaunchAtStartup({
    required bool enabled,
    required bool minimized,
  });

  Future<bool> getLaunchAtStartup();

  Future<void> showWindow();

  Future<void> hideToTray();

  Future<void> quitApplication();

  Future<void> setTrayTooltip(String text);

  Future<bool> getStartedMinimized();

  void setOnTrayCheckUpdate(void Function()? callback);
}

final class MethodChannelDesktopSystemAdapter
    implements DesktopSystemPlatformAdapter {
  MethodChannelDesktopSystemAdapter({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName) {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static const String channelName = 'vn.bvdkkh.message/desktop_system';

  final MethodChannel _channel;
  void Function()? _onTrayCheckUpdate;

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onTrayCheckUpdate') {
      _onTrayCheckUpdate?.call();
    }
    return null;
  }

  @override
  Future<bool> setRunInBackground(bool enabled) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'setRunInBackground',
        <String, Object>{'enabled': enabled},
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> setLaunchAtStartup({
    required bool enabled,
    required bool minimized,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'setLaunchAtStartup',
        <String, Object>{'enabled': enabled, 'minimized': minimized},
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> getLaunchAtStartup() async {
    try {
      return await _channel.invokeMethod<bool>('getLaunchAtStartup') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> showWindow() async {
    try {
      await _channel.invokeMethod<void>('showWindow');
    } catch (_) {}
  }

  @override
  Future<void> hideToTray() async {
    try {
      await _channel.invokeMethod<void>('hideToTray');
    } catch (_) {}
  }

  @override
  Future<void> quitApplication() async {
    try {
      await _channel.invokeMethod<void>('quitApplication');
    } catch (_) {}
  }

  @override
  Future<void> setTrayTooltip(String text) async {
    try {
      await _channel.invokeMethod<void>(
        'setTrayTooltip',
        <String, Object>{'text': text},
      );
    } catch (_) {}
  }

  @override
  Future<bool> getStartedMinimized() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'getStartupArgs',
      );
      return map?['startedMinimized'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  void setOnTrayCheckUpdate(void Function()? callback) {
    _onTrayCheckUpdate = callback;
  }
}

final class NoopDesktopSystemAdapter implements DesktopSystemPlatformAdapter {
  const NoopDesktopSystemAdapter();

  @override
  Future<bool> setRunInBackground(bool enabled) async => true;

  @override
  Future<bool> setLaunchAtStartup({
    required bool enabled,
    required bool minimized,
  }) async => true;

  @override
  Future<bool> getLaunchAtStartup() async => false;

  @override
  Future<void> showWindow() async {}

  @override
  Future<void> hideToTray() async {}

  @override
  Future<void> quitApplication() async {}

  @override
  Future<void> setTrayTooltip(String text) async {}

  @override
  Future<bool> getStartedMinimized() async => false;

  @override
  void setOnTrayCheckUpdate(void Function()? callback) {}
}

class DesktopSystemService {
  DesktopSystemService({DesktopSystemPlatformAdapter? adapter})
    : _adapter = adapter ?? _createDefaultAdapter();

  final DesktopSystemPlatformAdapter _adapter;

  static DesktopSystemPlatformAdapter _createDefaultAdapter() {
    if (kIsWeb ||
        !Platform.isWindows ||
        Platform.environment.containsKey('FLUTTER_TEST')) {
      return const NoopDesktopSystemAdapter();
    }
    return MethodChannelDesktopSystemAdapter();
  }

  Future<void> syncStartupAndBackground({
    required bool runInBackground,
    required bool launchAtStartup,
  }) async {
    await _adapter.setRunInBackground(runInBackground);
    await _adapter.setLaunchAtStartup(
      enabled: launchAtStartup,
      minimized: runInBackground,
    );
  }

  Future<bool> setRunInBackground(
    bool enabled, {
    required bool launchAtStartup,
  }) async {
    final ok = await _adapter.setRunInBackground(enabled);
    if (launchAtStartup) {
      await _adapter.setLaunchAtStartup(enabled: true, minimized: enabled);
    }
    return ok;
  }

  Future<bool> setLaunchAtStartup(
    bool enabled, {
    required bool minimized,
  }) {
    return _adapter.setLaunchAtStartup(enabled: enabled, minimized: minimized);
  }

  Future<bool> getLaunchAtStartup() => _adapter.getLaunchAtStartup();

  Future<void> showWindow() => _adapter.showWindow();

  Future<void> hideToTray() => _adapter.hideToTray();

  Future<void> quitApplication() => _adapter.quitApplication();

  Future<void> setTrayTooltip(String text) => _adapter.setTrayTooltip(text);

  Future<bool> getStartedMinimized() => _adapter.getStartedMinimized();

  void setOnTrayCheckUpdate(void Function()? callback) {
    _adapter.setOnTrayCheckUpdate(callback);
  }
}

final desktopSystemServiceProvider = Provider<DesktopSystemService>(
  (ref) => DesktopSystemService(),
);
