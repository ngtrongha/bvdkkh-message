import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/services/desktop_system_service.dart';
import '../../auth/providers/auth_providers.dart';
import '../../chat/providers/chat_providers.dart';

enum UpdateSource {
  auto('auto', 'Tự động (LAN → GitHub)'),
  lan('lan', 'Máy chủ LAN nội bộ'),
  github('github', 'GitHub Releases');

  const UpdateSource(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static UpdateSource fromWire(String raw) => switch (raw) {
    'lan' => UpdateSource.lan,
    'github' => UpdateSource.github,
    _ => UpdateSource.auto,
  };
}

enum CallVideoQuality {
  sd480('sd480', '480p • Tiết kiệm băng thông'),
  hd720('hd720', '720p • Chuẩn HD'),
  fhd1080('fhd1080', '1080p • Rõ nét phim X-Quang / CT');

  const CallVideoQuality(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static CallVideoQuality fromWire(String raw) => switch (raw) {
    'sd480' => CallVideoQuality.sd480,
    'fhd1080' => CallVideoQuality.fhd1080,
    _ => CallVideoQuality.hd720,
  };
}

final class AppSettings {
  const AppSettings({
    // Appearance & messaging
    required this.themeModeName,
    required this.messageFontScale,
    required this.compactConversationList,
    required this.enterToSend,
    required this.showRoomInfoByDefault,
    // Notifications & urgent alerts
    required this.desktopNotificationsEnabled,
    required this.messageSoundEnabled,
    required this.urgentBypassMute,
    required this.urgentRepeatAlert,
    required this.hideMessagePreview,
    required this.quietHoursEnabled,
    required this.quietStartHour,
    required this.quietEndHour,
    // Calls
    required this.autoMuteOnGroupCall,
    required this.autoCameraOffOnCall,
    required this.callRingtoneEnabled,
    required this.videoQuality,
    required this.noiseSuppressionEnabled,
    // Security & shift handover
    required this.autoLockMinutes,
    required this.quickLockPinEnabled,
    required this.quickLockPin,
    required this.wipeLocalDataOnShiftLogout,
    required this.confirmBeforeUrgentSend,
    required this.keepSignedIn,
    required this.rememberCredentials,
    required this.savedEmployeeCode,
    // Network & storage
    required this.lanServerUrl,
    required this.autoReconnectWs,
    required this.autoDownloadMaxMb,
    // Windows desktop lifecycle & auto-updater
    required this.runInBackground,
    required this.launchAtStartup,
    required this.autoCheckUpdates,
    required this.updateSource,
    required this.githubUpdateRepo,
  });

  final String themeModeName;
  final double messageFontScale;
  final bool compactConversationList;
  final bool enterToSend;
  final bool showRoomInfoByDefault;

  final bool desktopNotificationsEnabled;
  final bool messageSoundEnabled;
  final bool urgentBypassMute;
  final bool urgentRepeatAlert;
  final bool hideMessagePreview;
  final bool quietHoursEnabled;
  final int quietStartHour;
  final int quietEndHour;

  final bool autoMuteOnGroupCall;
  final bool autoCameraOffOnCall;
  final bool callRingtoneEnabled;
  final CallVideoQuality videoQuality;
  final bool noiseSuppressionEnabled;

  final int autoLockMinutes;
  final bool quickLockPinEnabled;
  final String quickLockPin;
  final bool wipeLocalDataOnShiftLogout;
  final bool confirmBeforeUrgentSend;
  final bool keepSignedIn;
  final bool rememberCredentials;
  final String savedEmployeeCode;

  final String lanServerUrl;
  final bool autoReconnectWs;
  final int autoDownloadMaxMb;

  final bool runInBackground;
  final bool launchAtStartup;
  final bool autoCheckUpdates;
  final UpdateSource updateSource;
  final String githubUpdateRepo;

  ThemeMode get themeMode => switch (themeModeName) {
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => ThemeMode.light,
  };

  AppSettings copyWith({
    String? themeModeName,
    double? messageFontScale,
    bool? compactConversationList,
    bool? enterToSend,
    bool? showRoomInfoByDefault,
    bool? desktopNotificationsEnabled,
    bool? messageSoundEnabled,
    bool? urgentBypassMute,
    bool? urgentRepeatAlert,
    bool? hideMessagePreview,
    bool? quietHoursEnabled,
    int? quietStartHour,
    int? quietEndHour,
    bool? autoMuteOnGroupCall,
    bool? autoCameraOffOnCall,
    bool? callRingtoneEnabled,
    CallVideoQuality? videoQuality,
    bool? noiseSuppressionEnabled,
    int? autoLockMinutes,
    bool? quickLockPinEnabled,
    String? quickLockPin,
    bool? wipeLocalDataOnShiftLogout,
    bool? confirmBeforeUrgentSend,
    bool? keepSignedIn,
    bool? rememberCredentials,
    String? savedEmployeeCode,
    String? lanServerUrl,
    bool? autoReconnectWs,
    int? autoDownloadMaxMb,
    bool? runInBackground,
    bool? launchAtStartup,
    bool? autoCheckUpdates,
    UpdateSource? updateSource,
    String? githubUpdateRepo,
  }) {
    return AppSettings(
      themeModeName: themeModeName ?? this.themeModeName,
      messageFontScale: messageFontScale ?? this.messageFontScale,
      compactConversationList:
          compactConversationList ?? this.compactConversationList,
      enterToSend: enterToSend ?? this.enterToSend,
      showRoomInfoByDefault:
          showRoomInfoByDefault ?? this.showRoomInfoByDefault,
      desktopNotificationsEnabled:
          desktopNotificationsEnabled ?? this.desktopNotificationsEnabled,
      messageSoundEnabled: messageSoundEnabled ?? this.messageSoundEnabled,
      urgentBypassMute: urgentBypassMute ?? this.urgentBypassMute,
      urgentRepeatAlert: urgentRepeatAlert ?? this.urgentRepeatAlert,
      hideMessagePreview: hideMessagePreview ?? this.hideMessagePreview,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartHour: quietStartHour ?? this.quietStartHour,
      quietEndHour: quietEndHour ?? this.quietEndHour,
      autoMuteOnGroupCall: autoMuteOnGroupCall ?? this.autoMuteOnGroupCall,
      autoCameraOffOnCall: autoCameraOffOnCall ?? this.autoCameraOffOnCall,
      callRingtoneEnabled: callRingtoneEnabled ?? this.callRingtoneEnabled,
      videoQuality: videoQuality ?? this.videoQuality,
      noiseSuppressionEnabled:
          noiseSuppressionEnabled ?? this.noiseSuppressionEnabled,
      autoLockMinutes: autoLockMinutes ?? this.autoLockMinutes,
      quickLockPinEnabled: quickLockPinEnabled ?? this.quickLockPinEnabled,
      quickLockPin: quickLockPin ?? this.quickLockPin,
      wipeLocalDataOnShiftLogout:
          wipeLocalDataOnShiftLogout ?? this.wipeLocalDataOnShiftLogout,
      confirmBeforeUrgentSend:
          confirmBeforeUrgentSend ?? this.confirmBeforeUrgentSend,
      keepSignedIn: keepSignedIn ?? this.keepSignedIn,
      rememberCredentials: rememberCredentials ?? this.rememberCredentials,
      savedEmployeeCode: savedEmployeeCode ?? this.savedEmployeeCode,
      lanServerUrl: lanServerUrl ?? this.lanServerUrl,
      autoReconnectWs: autoReconnectWs ?? this.autoReconnectWs,
      autoDownloadMaxMb: autoDownloadMaxMb ?? this.autoDownloadMaxMb,
      runInBackground: runInBackground ?? this.runInBackground,
      launchAtStartup: launchAtStartup ?? this.launchAtStartup,
      autoCheckUpdates: autoCheckUpdates ?? this.autoCheckUpdates,
      updateSource: updateSource ?? this.updateSource,
      githubUpdateRepo: githubUpdateRepo ?? this.githubUpdateRepo,
    );
  }
}

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final prefs = ref.watch(appPreferencesProvider);
    return AppSettings(
      themeModeName: prefs.themeModeName,
      messageFontScale: prefs.messageFontScale,
      compactConversationList: prefs.compactConversationList,
      enterToSend: prefs.enterToSend,
      showRoomInfoByDefault: prefs.showRoomInfoByDefault,
      desktopNotificationsEnabled: prefs.desktopNotificationsEnabled,
      messageSoundEnabled: prefs.messageSoundEnabled,
      urgentBypassMute: prefs.urgentBypassMute,
      urgentRepeatAlert: prefs.urgentRepeatAlert,
      hideMessagePreview: prefs.hideMessagePreview,
      quietHoursEnabled: prefs.quietHoursEnabled,
      quietStartHour: prefs.quietStartHour,
      quietEndHour: prefs.quietEndHour,
      autoMuteOnGroupCall: prefs.autoMuteOnGroupCall,
      autoCameraOffOnCall: prefs.autoCameraOffOnCall,
      callRingtoneEnabled: prefs.callRingtoneEnabled,
      videoQuality: CallVideoQuality.fromWire(prefs.videoQuality),
      noiseSuppressionEnabled: prefs.noiseSuppressionEnabled,
      autoLockMinutes: prefs.autoLockMinutes,
      quickLockPinEnabled: prefs.quickLockPinEnabled,
      quickLockPin: prefs.quickLockPin,
      wipeLocalDataOnShiftLogout: prefs.wipeLocalDataOnShiftLogout,
      confirmBeforeUrgentSend: prefs.confirmBeforeUrgentSend,
      keepSignedIn: prefs.keepSignedIn,
      rememberCredentials: prefs.rememberCredentials,
      savedEmployeeCode: prefs.savedEmployeeCode,
      lanServerUrl: prefs.lanServerUrl,
      autoReconnectWs: prefs.autoReconnectWs,
      autoDownloadMaxMb: prefs.autoDownloadMaxMb,
      runInBackground: prefs.runInBackground,
      launchAtStartup: prefs.launchAtStartup,
      autoCheckUpdates: prefs.autoCheckUpdates,
      updateSource: UpdateSource.fromWire(prefs.updateSourceName),
      githubUpdateRepo: prefs.githubUpdateRepo,
    );
  }

  Future<void> setThemeModeName(String mode) async {
    await ref.read(appPreferencesProvider).setThemeModeName(mode);
    if (!ref.mounted) return;
    state = state.copyWith(themeModeName: mode);
  }

  Future<void> setMessageFontScale(double scale) async {
    final clamped = scale.clamp(0.85, 1.35);
    await ref.read(appPreferencesProvider).setMessageFontScale(clamped);
    if (!ref.mounted) return;
    state = state.copyWith(messageFontScale: clamped);
  }

  Future<void> setCompactConversationList(bool value) async {
    await ref.read(appPreferencesProvider).setCompactConversationList(value);
    if (!ref.mounted) return;
    state = state.copyWith(compactConversationList: value);
  }

  Future<void> setEnterToSend(bool value) async {
    await ref.read(appPreferencesProvider).setEnterToSend(value);
    if (!ref.mounted) return;
    state = state.copyWith(enterToSend: value);
  }

  Future<void> setShowRoomInfoByDefault(bool value) async {
    await ref.read(appPreferencesProvider).setShowRoomInfoByDefault(value);
    if (!ref.mounted) return;
    state = state.copyWith(showRoomInfoByDefault: value);
  }

  Future<void> setDesktopNotificationsEnabled(bool value) async {
    await ref
        .read(appPreferencesProvider)
        .setDesktopNotificationsEnabled(value);
    if (!ref.mounted) return;
    state = state.copyWith(desktopNotificationsEnabled: value);
  }

  Future<void> setMessageSoundEnabled(bool value) async {
    await ref.read(appPreferencesProvider).setMessageSoundEnabled(value);
    if (!ref.mounted) return;
    state = state.copyWith(messageSoundEnabled: value);
  }

  Future<void> setUrgentBypassMute(bool value) async {
    await ref.read(appPreferencesProvider).setUrgentBypassMute(value);
    if (!ref.mounted) return;
    state = state.copyWith(urgentBypassMute: value);
  }

  Future<void> setUrgentRepeatAlert(bool value) async {
    await ref.read(appPreferencesProvider).setUrgentRepeatAlert(value);
    if (!ref.mounted) return;
    state = state.copyWith(urgentRepeatAlert: value);
  }

  Future<void> setHideMessagePreview(bool value) async {
    await ref.read(appPreferencesProvider).setHideMessagePreview(value);
    if (!ref.mounted) return;
    state = state.copyWith(hideMessagePreview: value);
  }

  Future<void> setQuietHoursEnabled(bool value) async {
    await ref.read(appPreferencesProvider).setQuietHoursEnabled(value);
    if (!ref.mounted) return;
    state = state.copyWith(quietHoursEnabled: value);
  }

  Future<void> setQuietStartHour(int hour) async {
    final clamped = hour.clamp(0, 23);
    await ref.read(appPreferencesProvider).setQuietStartHour(clamped);
    if (!ref.mounted) return;
    state = state.copyWith(quietStartHour: clamped);
  }

  Future<void> setQuietEndHour(int hour) async {
    final clamped = hour.clamp(0, 23);
    await ref.read(appPreferencesProvider).setQuietEndHour(clamped);
    if (!ref.mounted) return;
    state = state.copyWith(quietEndHour: clamped);
  }

  Future<void> setAutoMuteOnGroupCall(bool value) async {
    await ref.read(appPreferencesProvider).setAutoMuteOnGroupCall(value);
    if (!ref.mounted) return;
    state = state.copyWith(autoMuteOnGroupCall: value);
  }

  Future<void> setAutoCameraOffOnCall(bool value) async {
    await ref.read(appPreferencesProvider).setAutoCameraOffOnCall(value);
    if (!ref.mounted) return;
    state = state.copyWith(autoCameraOffOnCall: value);
  }

  Future<void> setCallRingtoneEnabled(bool value) async {
    await ref.read(appPreferencesProvider).setCallRingtoneEnabled(value);
    if (!ref.mounted) return;
    state = state.copyWith(callRingtoneEnabled: value);
  }

  Future<void> setVideoQuality(CallVideoQuality quality) async {
    await ref.read(appPreferencesProvider).setVideoQuality(quality.wireValue);
    if (!ref.mounted) return;
    state = state.copyWith(videoQuality: quality);
  }

  Future<void> setNoiseSuppressionEnabled(bool value) async {
    await ref.read(appPreferencesProvider).setNoiseSuppressionEnabled(value);
    if (!ref.mounted) return;
    state = state.copyWith(noiseSuppressionEnabled: value);
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    final clamped = minutes.clamp(1, 120);
    await ref.read(appPreferencesProvider).setAutoLockMinutes(clamped);
    if (!ref.mounted) return;
    state = state.copyWith(autoLockMinutes: clamped);
  }

  Future<void> setQuickLockPin({required bool enabled, String? pin}) async {
    final prefs = ref.read(appPreferencesProvider);
    await prefs.setQuickLockPinEnabled(enabled);
    var storedPin = state.quickLockPin;
    if (pin != null) {
      await prefs.setQuickLockPin(pin);
      storedPin = prefs.quickLockPin;
    }
    if (!ref.mounted) return;
    state = state.copyWith(quickLockPinEnabled: enabled, quickLockPin: storedPin);
  }

  bool verifyQuickLockPin(String input) {
    if (!state.quickLockPinEnabled || state.quickLockPin.isEmpty) {
      return true;
    }
    return ref.read(appPreferencesProvider).verifyQuickLockPin(input);
  }

  Future<void> setWipeLocalDataOnShiftLogout(bool value) async {
    await ref.read(appPreferencesProvider).setWipeLocalDataOnShiftLogout(value);
    if (!ref.mounted) return;
    state = state.copyWith(wipeLocalDataOnShiftLogout: value);
  }

  Future<void> setConfirmBeforeUrgentSend(bool value) async {
    await ref.read(appPreferencesProvider).setConfirmBeforeUrgentSend(value);
    if (!ref.mounted) return;
    state = state.copyWith(confirmBeforeUrgentSend: value);
  }

  Future<void> setKeepSignedIn(bool value) async {
    final prefs = ref.read(appPreferencesProvider);
    await prefs.setKeepSignedIn(value);
    if (!value) {
      await prefs.clearSavedSession();
    } else {
      final auth = ref.read(authControllerProvider);
      if (auth.user != null) {
        await prefs.saveAuthSession(
          user: auth.user!,
          isLiveServerMode: auth.isLiveServerMode,
          accessToken: auth.accessToken,
          refreshToken: prefs.savedRefreshToken.isNotEmpty
              ? prefs.savedRefreshToken
              : null,
        );
      }
    }
    if (!ref.mounted) return;
    state = state.copyWith(keepSignedIn: value);
  }

  Future<void> clearSavedCredentials() async {
    await ref.read(appPreferencesProvider).clearSavedCredentials();
    if (!ref.mounted) return;
    state = state.copyWith(
      rememberCredentials: false,
      savedEmployeeCode: '',
    );
  }

  Future<void> setLanServerUrl(String url) async {
    final trimmed = url.trim();
    await ref.read(appPreferencesProvider).setLanServerUrl(trimmed);
    if (!ref.mounted) return;
    state = state.copyWith(lanServerUrl: trimmed);
  }

  Future<void> setAutoReconnectWs(bool value) async {
    await ref.read(appPreferencesProvider).setAutoReconnectWs(value);
    if (!ref.mounted) return;
    state = state.copyWith(autoReconnectWs: value);
  }

  Future<void> setAutoDownloadMaxMb(int maxMb) async {
    final clamped = maxMb.clamp(0, 100);
    await ref.read(appPreferencesProvider).setAutoDownloadMaxMb(clamped);
    if (!ref.mounted) return;
    state = state.copyWith(autoDownloadMaxMb: clamped);
  }

  Future<void> setRunInBackground(bool value) async {
    await ref.read(appPreferencesProvider).setRunInBackground(value);
    await ref
        .read(desktopSystemServiceProvider)
        .setRunInBackground(value, launchAtStartup: state.launchAtStartup);
    if (!ref.mounted) return;
    state = state.copyWith(runInBackground: value);
  }

  Future<void> setLaunchAtStartup(bool value) async {
    await ref.read(appPreferencesProvider).setLaunchAtStartup(value);
    await ref
        .read(desktopSystemServiceProvider)
        .setLaunchAtStartup(value, minimized: state.runInBackground);
    if (!ref.mounted) return;
    state = state.copyWith(launchAtStartup: value);
  }

  Future<void> setAutoCheckUpdates(bool value) async {
    await ref.read(appPreferencesProvider).setAutoCheckUpdates(value);
    if (!ref.mounted) return;
    state = state.copyWith(autoCheckUpdates: value);
  }

  Future<void> setUpdateSource(UpdateSource source) async {
    await ref.read(appPreferencesProvider).setUpdateSourceName(source.wireValue);
    if (!ref.mounted) return;
    state = state.copyWith(updateSource: source);
  }

  Future<void> setGithubUpdateRepo(String repo) async {
    final trimmed = repo.trim();
    await ref.read(appPreferencesProvider).setGithubUpdateRepo(trimmed);
    if (!ref.mounted) return;
    state = state.copyWith(githubUpdateRepo: trimmed);
  }

  Future<int> clearAllDrafts() {
    return ref.read(appPreferencesProvider).clearAllDrafts();
  }

  Future<void> resetDefaults() async {
    await ref
        .read(appPreferencesProvider)
        .resetUserSettingsPreservingNetwork();
    await ref
        .read(desktopSystemServiceProvider)
        .syncStartupAndBackground(runInBackground: true, launchAtStartup: true);
    if (!ref.mounted) return;
    ref.invalidateSelf();
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
