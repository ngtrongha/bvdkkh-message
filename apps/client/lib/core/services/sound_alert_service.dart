import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../features/settings/providers/settings_providers.dart';

/// Plays bundled hospital WAV sound effects and incoming call ringtones.
/// Safe no-op in headless widget tests or devices without audio output.
class SoundAlertService {
  SoundAlertService();

  AudioPlayer? _fxPlayer;
  AudioPlayer? _ringPlayer;
  Timer? _urgentRepeatTimer;
  int _urgentRepeatCount = 0;

  static bool isWithinQuietHours(AppSettings settings, [DateTime? now]) {
    if (!settings.quietHoursEnabled) return false;
    final hour = (now ?? DateTime.now()).hour;
    final start = settings.quietStartHour;
    final end = settings.quietEndHour;
    if (start == end) return false;
    if (start < end) {
      return hour >= start && hour < end;
    }
    return hour >= start || hour < end;
  }

  AudioPlayer? _ensureFxPlayer() {
    try {
      return _fxPlayer ??= AudioPlayer();
    } catch (_) {
      return null;
    }
  }

  AudioPlayer? _ensureRingPlayer() {
    try {
      return _ringPlayer ??= AudioPlayer();
    } catch (_) {
      return null;
    }
  }

  Future<void> playMessageChime(AppSettings settings) async {
    if (!settings.messageSoundEnabled) return;
    if (isWithinQuietHours(settings)) return;
    await _playAssetOnce('sounds/message_chime.wav', volume: 0.7);
  }

  Future<void> playUrgentAlert(AppSettings settings) async {
    if (isWithinQuietHours(settings) && !settings.urgentBypassMute) return;
    stopUrgentRepeat();
    await _playAssetOnce('sounds/urgent_alert.wav', volume: 0.9);
    if (settings.urgentRepeatAlert) {
      _urgentRepeatCount = 0;
      _urgentRepeatTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
        _urgentRepeatCount++;
        if (_urgentRepeatCount > 4) {
          timer.cancel();
          _urgentRepeatTimer = null;
          return;
        }
        _playAssetOnce('sounds/urgent_alert.wav', volume: 0.85);
      });
    }
  }

  void stopUrgentRepeat() {
    _urgentRepeatTimer?.cancel();
    _urgentRepeatTimer = null;
    _urgentRepeatCount = 0;
  }

  Future<void> startCallRingtone(AppSettings settings) async {
    if (!settings.callRingtoneEnabled) return;
    try {
      final player = _ensureRingPlayer();
      if (player == null) return;
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(0.85);
      await player.play(AssetSource('sounds/call_ringtone.wav'));
    } catch (_) {
      // Ignore audio errors in headless/test environments
    }
  }

  Future<void> stopCallRingtone() async {
    try {
      await _ringPlayer?.stop();
      await _ringPlayer?.release();
    } catch (_) {}
  }

  /// Releases and recreates underlying Media Foundation audio players so
  /// Windows Core Audio never holds stale playback handles after a call.
  Future<void> resetPlayers() async {
    stopUrgentRepeat();
    final fx = _fxPlayer;
    final ring = _ringPlayer;
    _fxPlayer = null;
    _ringPlayer = null;
    for (final player in [ring, fx]) {
      if (player == null) continue;
      try {
        await player.stop();
      } catch (_) {}
      try {
        await player.release();
      } catch (_) {}
      try {
        await player.dispose();
      } catch (_) {}
    }
  }

  Future<void> _playAssetOnce(String assetPath, {double volume = 0.8}) async {
    try {
      final player = _ensureFxPlayer();
      if (player == null) return;
      await player.stop();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(volume);
      await player.play(AssetSource(assetPath));
    } catch (_) {
      // Ignore audio errors in headless/test environments
    }
  }

  Future<void> dispose() async {
    stopUrgentRepeat();
    try {
      await _fxPlayer?.dispose();
    } catch (_) {}
    try {
      await _ringPlayer?.dispose();
    } catch (_) {}
  }
}

final soundAlertServiceProvider = Provider<SoundAlertService>((ref) {
  final service = SoundAlertService();
  ref.onDispose(service.dispose);
  return service;
});
