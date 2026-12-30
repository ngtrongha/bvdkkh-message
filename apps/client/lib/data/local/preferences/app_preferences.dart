import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce/hive.dart';

import 'package:uuid/uuid.dart';

import '../../../core/config/app_build_info.dart';
import '../../../core/services/app_storage_paths.dart';
import '../../../domain/models/staff_user.dart';

/// Fast synchronous key-value store backed by `hive_ce` for UI preferences and drafts.
/// Sensitive database keys and auth tokens are kept in OS secure storage instead.
class AppPreferences {
  AppPreferences(this._box, {this.isEncrypted = true});

  static const String _boxName = 'bvdkkh_prefs';
  static const String _hiveKeySlot = 'bvdkkh_hive_cipher_key';
  static const String _sqliteKeySlot = 'bvdkkh_sqlite_cipher_key';
  static const String _lanServerUrlKey = 'lan_server_url';
  static const String _deviceIdKey = 'device_id';
  static const String _draftPrefix = 'draft_';
  static const String _mutedConvPrefix = 'muted_conv_';

  // Appearance & messaging
  static const String _themeModeKey = 'theme_mode';
  static const String _messageFontScaleKey = 'message_font_scale';
  static const String _compactConversationListKey = 'compact_conversation_list';
  static const String _enterToSendKey = 'enter_to_send';
  static const String _showRoomInfoDefaultKey = 'show_room_info_default';

  // Notifications & urgent clinical alerts
  static const String _desktopNotificationsKey = 'desktop_notifications';
  static const String _messageSoundKey = 'message_sound';
  static const String _urgentBypassMuteKey = 'urgent_bypass_mute';
  static const String _urgentRepeatAlertKey = 'urgent_repeat_alert';
  static const String _hideMessagePreviewKey = 'hide_message_preview';
  static const String _quietHoursEnabledKey = 'quiet_hours_enabled';
  static const String _quietStartHourKey = 'quiet_start_hour';
  static const String _quietEndHourKey = 'quiet_end_hour';

  // Calls (LiveKit SFU LAN)
  static const String _autoMuteGroupCallKey = 'auto_mute_group_call';
  static const String _autoCameraOffCallKey = 'auto_camera_off_call';
  static const String _callRingtoneKey = 'call_ringtone';
  static const String _callVideoQualityKey = 'call_video_quality';
  static const String _noiseSuppressionKey = 'noise_suppression';

  // Security & shift handover
  static const String _autoLockMinutesKey = 'auto_lock_minutes';
  static const String _quickLockPinEnabledKey = 'quick_lock_pin_enabled';
  static const String _quickLockPinKey = 'quick_lock_pin';
  static const String _wipeOnShiftLogoutKey = 'wipe_on_shift_logout';
  static const String _confirmUrgentSendKey = 'confirm_urgent_send';

  // Network & storage
  static const String _autoReconnectWsKey = 'auto_reconnect_ws';
  static const String _autoDownloadMaxMbKey = 'auto_download_max_mb';

  // Windows desktop lifecycle & auto-updater (defaults ON)
  static const String _runInBackgroundKey = 'run_in_background';
  static const String _launchAtStartupKey = 'launch_at_startup';
  static const String _autoCheckUpdatesKey = 'auto_check_updates';
  static const String _updateSourceKey = 'update_source';
  static const String _githubUpdateRepoKey = 'github_update_repo';

  // Auth session & remembered credentials (stored inside AES-256 encrypted box)
  static const String _keepSignedInKey = 'keep_signed_in';
  static const String _rememberCredentialsKey = 'remember_credentials';
  static const String _savedEmployeeCodeKey = 'saved_employee_code';
  static const String _savedPasswordKey = 'saved_password';
  static const String _savedAccessTokenKey = 'saved_access_token';
  static const String _savedRefreshTokenKey = 'saved_refresh_token';
  static const String _savedSessionIsLiveKey = 'saved_session_is_live';
  static const String _savedSessionUserJsonKey = 'saved_session_user_json';

  static const Set<String> _preservedOnResetKeys = {
    _lanServerUrlKey,
    _deviceIdKey,
    _githubUpdateRepoKey,
    _keepSignedInKey,
    _rememberCredentialsKey,
    _savedEmployeeCodeKey,
    _savedPasswordKey,
    _savedAccessTokenKey,
    _savedRefreshTokenKey,
    _savedSessionIsLiveKey,
    _savedSessionUserJsonKey,
  };

  final Box<dynamic> _box;
  final bool isEncrypted;
  String _ephemeralAccessToken = '';
  String _ephemeralRefreshToken = '';
  Uint8List? _cachedPinnedCaPem;

  Future<Uint8List?> loadPinnedCaPem() async {
    if (_cachedPinnedCaPem != null) return _cachedPinnedCaPem;
    try {
      final caFile = await AppStoragePaths.pinnedCaFile();
      if (await caFile.exists()) {
        final bytes = await caFile.readAsBytes();
        if (bytes.isNotEmpty) {
          _cachedPinnedCaPem = bytes;
          return bytes;
        }
      }
    } catch (_) {}
    return null;
  }

  Uint8List? get cachedPinnedCaPem => _cachedPinnedCaPem;

  static Future<AppPreferences> open({
    FlutterSecureStorage? secureStorage,
    bool encrypted = true,
    Directory? storageDirectory,
  }) async {
    try {
      final hiveDir = storageDirectory ?? await AppStoragePaths.prefsDir();
      await hiveDir.create(recursive: true);
      Hive.init(hiveDir.path);
    } catch (_) {
      return MemoryAppPreferences();
    }

    if (encrypted) {
      final storage = secureStorage ?? const FlutterSecureStorage();
      try {
        final keyBytes = await _loadOrCreateCipherKey(storage);
        final cipher = HiveAesCipher(keyBytes);
        try {
          final box = await Hive.openBox<dynamic>(
            _boxName,
            encryptionCipher: cipher,
          );
          await box.delete(_savedPasswordKey);
          final prefs = AppPreferences(box, isEncrypted: true);
          await prefs.loadPinnedCaPem();
          return prefs;
        } catch (_) {
          // Box may have been encrypted with an older key (e.g. after app rename).
          // Delete the stale/corrupted box and recreate cleanly with the current key.
          try {
            await Hive.deleteBoxFromDisk(_boxName);
          } catch (_) {}
          final box = await Hive.openBox<dynamic>(
            _boxName,
            encryptionCipher: cipher,
          );
          final prefs = AppPreferences(box, isEncrypted: true);
          await prefs.loadPinnedCaPem();
          return prefs;
        }
      } catch (_) {
        // Fall through to unencrypted local fallback (tokens will stay in RAM only).
      }
    }

    try {
      final box = await Hive.openBox<dynamic>(_boxName);
      await box.delete(_savedPasswordKey);
      await box.delete(_savedAccessTokenKey);
      await box.delete(_savedRefreshTokenKey);
      final prefs = AppPreferences(box, isEncrypted: false);
      await prefs.loadPinnedCaPem();
      return prefs;
    } catch (_) {
      try {
        await Hive.deleteBoxFromDisk(_boxName);
        final box = await Hive.openBox<dynamic>(_boxName);
        final prefs = AppPreferences(box, isEncrypted: false);
        await prefs.loadPinnedCaPem();
        return prefs;
      } catch (_) {
        return MemoryAppPreferences();
      }
    }
  }

  /// Reads or creates the 32-byte SQLite encryption key in OS secure storage.
  static Future<String?> loadOrCreateDatabaseKey({
    FlutterSecureStorage? secureStorage,
  }) async {
    final storage = secureStorage ?? const FlutterSecureStorage();
    try {
      final existing = await storage.read(key: _sqliteKeySlot);
      if (existing != null && existing.isNotEmpty) {
        return existing;
      }
      final generated = Hive.generateSecureKey();
      final hex = generated
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      await storage.write(key: _sqliteKeySlot, value: hex);
      return hex;
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> _loadOrCreateCipherKey(
    FlutterSecureStorage storage,
  ) async {
    final existing = await storage.read(key: _hiveKeySlot);
    if (existing != null && existing.isNotEmpty) {
      return base64Url.decode(existing);
    }
    final generated = Hive.generateSecureKey();
    await storage.write(
      key: _hiveKeySlot,
      value: base64UrlEncode(Uint8List.fromList(generated)),
    );
    return Uint8List.fromList(generated);
  }

  // Network & Device
  String get lanServerUrl =>
      _box.get(_lanServerUrlKey, defaultValue: 'https://chat.bvdkkh.local')
          as String;

  Future<void> setLanServerUrl(String url) =>
      _box.put(_lanServerUrlKey, url.trim());

  String getOrCreateDeviceId() {
    final existing = _box.get(_deviceIdKey) as String?;
    if (existing != null && existing.isNotEmpty) return existing;
    final created = const Uuid().v4();
    _box.put(_deviceIdKey, created);
    return created;
  }

  bool get autoReconnectWs =>
      _box.get(_autoReconnectWsKey, defaultValue: true) as bool;

  Future<void> setAutoReconnectWs(bool value) =>
      _box.put(_autoReconnectWsKey, value);

  int get autoDownloadMaxMb =>
      _box.get(_autoDownloadMaxMbKey, defaultValue: 15) as int;

  Future<void> setAutoDownloadMaxMb(int maxMb) =>
      _box.put(_autoDownloadMaxMbKey, maxMb.clamp(0, 100));

  // Windows desktop lifecycle & auto-updater
  bool get runInBackground =>
      _box.get(_runInBackgroundKey, defaultValue: true) as bool;

  Future<void> setRunInBackground(bool value) =>
      _box.put(_runInBackgroundKey, value);

  bool get launchAtStartup =>
      _box.get(_launchAtStartupKey, defaultValue: true) as bool;

  Future<void> setLaunchAtStartup(bool value) =>
      _box.put(_launchAtStartupKey, value);

  bool get autoCheckUpdates =>
      _box.get(_autoCheckUpdatesKey, defaultValue: true) as bool;

  Future<void> setAutoCheckUpdates(bool value) =>
      _box.put(_autoCheckUpdatesKey, value);

  String get updateSourceName =>
      _box.get(_updateSourceKey, defaultValue: 'lan') as String;

  Future<void> setUpdateSourceName(String source) =>
      _box.put(_updateSourceKey, source);

  String get githubUpdateRepo =>
      _box.get(
        _githubUpdateRepoKey,
        defaultValue: AppBuildInfo.defaultGithubRepo,
      ) as String;

  Future<void> setGithubUpdateRepo(String repo) =>
      _box.put(_githubUpdateRepoKey, repo.trim());

  // Appearance & messaging
  String get themeModeName =>
      _box.get(_themeModeKey, defaultValue: 'light') as String;

  Future<void> setThemeModeName(String mode) => _box.put(_themeModeKey, mode);

  double get messageFontScale =>
      (_box.get(_messageFontScaleKey, defaultValue: 1.0) as num).toDouble();

  Future<void> setMessageFontScale(double scale) =>
      _box.put(_messageFontScaleKey, scale.clamp(0.85, 1.35));

  bool get compactConversationList =>
      _box.get(_compactConversationListKey, defaultValue: false) as bool;

  Future<void> setCompactConversationList(bool value) =>
      _box.put(_compactConversationListKey, value);

  bool get enterToSend =>
      _box.get(_enterToSendKey, defaultValue: true) as bool;

  Future<void> setEnterToSend(bool value) => _box.put(_enterToSendKey, value);

  bool get showRoomInfoByDefault =>
      _box.get(_showRoomInfoDefaultKey, defaultValue: true) as bool;

  Future<void> setShowRoomInfoByDefault(bool value) =>
      _box.put(_showRoomInfoDefaultKey, value);

  // Notifications & urgent alerts
  bool get desktopNotificationsEnabled =>
      _box.get(_desktopNotificationsKey, defaultValue: true) as bool;

  Future<void> setDesktopNotificationsEnabled(bool value) =>
      _box.put(_desktopNotificationsKey, value);

  bool get messageSoundEnabled =>
      _box.get(_messageSoundKey, defaultValue: true) as bool;

  Future<void> setMessageSoundEnabled(bool value) =>
      _box.put(_messageSoundKey, value);

  bool get urgentBypassMute =>
      _box.get(_urgentBypassMuteKey, defaultValue: true) as bool;

  Future<void> setUrgentBypassMute(bool value) =>
      _box.put(_urgentBypassMuteKey, value);

  bool get urgentRepeatAlert =>
      _box.get(_urgentRepeatAlertKey, defaultValue: true) as bool;

  Future<void> setUrgentRepeatAlert(bool value) =>
      _box.put(_urgentRepeatAlertKey, value);

  bool get hideMessagePreview =>
      _box.get(_hideMessagePreviewKey, defaultValue: true) as bool;

  Future<void> setHideMessagePreview(bool value) =>
      _box.put(_hideMessagePreviewKey, value);

  bool get quietHoursEnabled =>
      _box.get(_quietHoursEnabledKey, defaultValue: false) as bool;

  Future<void> setQuietHoursEnabled(bool value) =>
      _box.put(_quietHoursEnabledKey, value);

  int get quietStartHour =>
      _box.get(_quietStartHourKey, defaultValue: 22) as int;

  Future<void> setQuietStartHour(int hour) =>
      _box.put(_quietStartHourKey, hour.clamp(0, 23));

  int get quietEndHour => _box.get(_quietEndHourKey, defaultValue: 6) as int;

  Future<void> setQuietEndHour(int hour) =>
      _box.put(_quietEndHourKey, hour.clamp(0, 23));

  // Calls
  bool get autoMuteOnGroupCall =>
      _box.get(_autoMuteGroupCallKey, defaultValue: true) as bool;

  Future<void> setAutoMuteOnGroupCall(bool value) =>
      _box.put(_autoMuteGroupCallKey, value);

  bool get autoCameraOffOnCall =>
      _box.get(_autoCameraOffCallKey, defaultValue: false) as bool;

  Future<void> setAutoCameraOffOnCall(bool value) =>
      _box.put(_autoCameraOffCallKey, value);

  bool get callRingtoneEnabled =>
      _box.get(_callRingtoneKey, defaultValue: true) as bool;

  Future<void> setCallRingtoneEnabled(bool value) =>
      _box.put(_callRingtoneKey, value);

  String get videoQuality =>
      _box.get(_callVideoQualityKey, defaultValue: 'hd720') as String;

  Future<void> setVideoQuality(String quality) =>
      _box.put(_callVideoQualityKey, quality);

  bool get noiseSuppressionEnabled =>
      _box.get(_noiseSuppressionKey, defaultValue: true) as bool;

  Future<void> setNoiseSuppressionEnabled(bool value) =>
      _box.put(_noiseSuppressionKey, value);

  // Security & shift handover
  int get autoLockMinutes =>
      _box.get(_autoLockMinutesKey, defaultValue: 15) as int;

  Future<void> setAutoLockMinutes(int minutes) =>
      _box.put(_autoLockMinutesKey, minutes.clamp(1, 120));

  bool get quickLockPinEnabled =>
      _box.get(_quickLockPinEnabledKey, defaultValue: false) as bool;

  Future<void> setQuickLockPinEnabled(bool value) =>
      _box.put(_quickLockPinEnabledKey, value);

  String get quickLockPin =>
      _box.get(_quickLockPinKey, defaultValue: '') as String;

  String _hashPin(String rawPin) {
    final salt = getOrCreateDeviceId();
    final digest = sha256.convert(utf8.encode('$salt:${rawPin.trim()}'));
    return 'sha256:$digest';
  }

  Future<void> setQuickLockPin(String pin) {
    final trimmed = pin.trim();
    if (trimmed.isEmpty) return _box.put(_quickLockPinKey, '');
    final stored = trimmed.startsWith('sha256:') ? trimmed : _hashPin(trimmed);
    return _box.put(_quickLockPinKey, stored);
  }

  bool verifyQuickLockPin(String input) {
    final stored = quickLockPin;
    if (stored.isEmpty) return true;
    final trimmed = input.trim();
    if (stored.startsWith('sha256:')) {
      return _hashPin(trimmed) == stored;
    }
    // Legacy plaintext PIN: match once and upgrade in place to hashed form.
    if (trimmed == stored) {
      setQuickLockPin(trimmed);
      return true;
    }
    return false;
  }

  bool get wipeLocalDataOnShiftLogout =>
      _box.get(_wipeOnShiftLogoutKey, defaultValue: true) as bool;

  Future<void> setWipeLocalDataOnShiftLogout(bool value) =>
      _box.put(_wipeOnShiftLogoutKey, value);

  bool get confirmBeforeUrgentSend =>
      _box.get(_confirmUrgentSendKey, defaultValue: false) as bool;

  Future<void> setConfirmBeforeUrgentSend(bool value) =>
      _box.put(_confirmUrgentSendKey, value);

  // Auth session & remembered credentials
  bool get keepSignedIn =>
      _box.get(_keepSignedInKey, defaultValue: true) as bool;

  Future<void> setKeepSignedIn(bool value) => _box.put(_keepSignedInKey, value);

  bool get rememberCredentials =>
      _box.get(_rememberCredentialsKey, defaultValue: false) as bool;

  Future<void> setRememberCredentials(bool value) =>
      _box.put(_rememberCredentialsKey, value);

  String get savedEmployeeCode =>
      _box.get(_savedEmployeeCodeKey, defaultValue: '') as String;

  /// Passwords are never persisted to disk; kept only as an empty compatibility getter.
  String get savedPassword => '';

  bool get hasSavedCredentials =>
      rememberCredentials && savedEmployeeCode.isNotEmpty;

  Future<void> saveCredentials({
    required String employeeCode,
    required String password,
  }) async {
    await _box.put(_rememberCredentialsKey, true);
    await _box.put(_savedEmployeeCodeKey, employeeCode.trim().toUpperCase());
    await _box.delete(_savedPasswordKey);
  }

  Future<void> clearSavedCredentials() async {
    await _box.put(_rememberCredentialsKey, false);
    await _box.delete(_savedEmployeeCodeKey);
    await _box.delete(_savedPasswordKey);
  }

  String get savedAccessToken => isEncrypted
      ? _box.get(_savedAccessTokenKey, defaultValue: '') as String
      : _ephemeralAccessToken;

  String get savedRefreshToken => isEncrypted
      ? _box.get(_savedRefreshTokenKey, defaultValue: '') as String
      : _ephemeralRefreshToken;

  bool get savedSessionIsLive =>
      _box.get(_savedSessionIsLiveKey, defaultValue: false) as bool;

  String get savedSessionUserJson =>
      _box.get(_savedSessionUserJsonKey, defaultValue: '') as String;

  bool get hasSavedSession => savedSessionUserJson.isNotEmpty;

  Future<void> saveAuthSession({
    required StaffUser user,
    required bool isLiveServerMode,
    String? accessToken,
    String? refreshToken,
  }) async {
    await _box.put(_savedSessionUserJsonKey, jsonEncode(user.toJson()));
    await _box.put(_savedSessionIsLiveKey, isLiveServerMode);
    if (isEncrypted) {
      await _box.put(_savedAccessTokenKey, accessToken ?? '');
      await _box.put(_savedRefreshTokenKey, refreshToken ?? '');
    } else {
      _ephemeralAccessToken = accessToken ?? '';
      _ephemeralRefreshToken = refreshToken ?? '';
      await _box.delete(_savedAccessTokenKey);
      await _box.delete(_savedRefreshTokenKey);
    }
  }

  Future<void> updateSavedSessionUser(StaffUser user) async {
    if (!hasSavedSession) return;
    await _box.put(_savedSessionUserJsonKey, jsonEncode(user.toJson()));
  }

  StaffUser? loadSavedSessionUser() {
    final raw = savedSessionUserJson;
    if (raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return StaffUser.fromJson(decoded);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSavedSession() async {
    _ephemeralAccessToken = '';
    _ephemeralRefreshToken = '';
    await _box.delete(_savedAccessTokenKey);
    await _box.delete(_savedRefreshTokenKey);
    await _box.delete(_savedSessionIsLiveKey);
    await _box.delete(_savedSessionUserJsonKey);
  }

  // Drafts & maintenance
  bool isConversationMuted(String conversationId) =>
      _box.get('$_mutedConvPrefix$conversationId', defaultValue: false) as bool;

  Future<void> setConversationMuted(String conversationId, bool muted) {
    final key = '$_mutedConvPrefix$conversationId';
    if (!muted) {
      return _box.delete(key);
    }
    return _box.put(key, true);
  }

  Set<String> get mutedConversationIds => _box.keys
      .whereType<String>()
      .where((k) => k.startsWith(_mutedConvPrefix) && _box.get(k) == true)
      .map((k) => k.substring(_mutedConvPrefix.length))
      .toSet();

  String getDraft(String conversationId) =>
      _box.get('$_draftPrefix$conversationId', defaultValue: '') as String;

  Future<void> setDraft(String conversationId, String text) {
    final key = '$_draftPrefix$conversationId';
    if (text.isEmpty) {
      return _box.delete(key);
    }
    return _box.put(key, text);
  }

  Future<int> clearAllDrafts() async {
    final keysToDelete = _box.keys
        .whereType<String>()
        .where((k) => k.startsWith(_draftPrefix))
        .toList();
    if (keysToDelete.isNotEmpty) {
      await _box.deleteAll(keysToDelete);
    }
    return keysToDelete.length;
  }

  Future<void> resetUserSettingsPreservingNetwork() async {
    final keysToDelete = _box.keys
        .whereType<String>()
        .where(
          (k) =>
              !_preservedOnResetKeys.contains(k) && !k.startsWith(_draftPrefix),
        )
        .toList();
    if (keysToDelete.isNotEmpty) {
      await _box.deleteAll(keysToDelete);
    }
  }

  /// Always clears saved session tokens on shift logout while preserving
  /// `lan_server_url`, `device_id`, `keep_signed_in`, and remembered
  /// credentials (when the user opted in).
  Future<void> clearAllForShiftLogout() async {
    final preserveCredentials = rememberCredentials;
    final keysToDelete = _box.keys.whereType<String>().where((k) {
      if (k == _lanServerUrlKey ||
          k == _deviceIdKey ||
          k == _runInBackgroundKey ||
          k == _launchAtStartupKey ||
          k == _autoCheckUpdatesKey ||
          k == _updateSourceKey ||
          k == _githubUpdateRepoKey ||
          k == _keepSignedInKey ||
          k == _rememberCredentialsKey) {
        return false;
      }
      if (preserveCredentials &&
          (k == _savedEmployeeCodeKey || k == _savedPasswordKey)) {
        return false;
      }
      return true;
    }).toList();
    if (keysToDelete.isNotEmpty) {
      await _box.deleteAll(keysToDelete);
    }
  }
}

/// In-memory preferences stub for unit/widget tests.
class MemoryAppPreferences implements AppPreferences {
  MemoryAppPreferences({Uint8List? pinnedCaPem})
      : _cachedPinnedCaPem = pinnedCaPem;

  final Map<String, dynamic> _data = {};

  @override
  bool get isEncrypted => true;

  @override
  String _ephemeralAccessToken = '';

  @override
  String _ephemeralRefreshToken = '';

  @override
  Uint8List? _cachedPinnedCaPem;

  @override
  Future<Uint8List?> loadPinnedCaPem() async => _cachedPinnedCaPem;

  @override
  Uint8List? get cachedPinnedCaPem => _cachedPinnedCaPem;

  @override
  Box<dynamic> get _box => throw UnimplementedError();

  @override
  String get lanServerUrl =>
      (_data['lan_server_url'] as String?) ?? 'https://chat.bvdkkh.local';

  @override
  Future<void> setLanServerUrl(String url) async {
    _data['lan_server_url'] = url.trim();
  }

  @override
  String getOrCreateDeviceId() {
    final existing = _data['device_id'] as String?;
    if (existing != null && existing.isNotEmpty) return existing;
    final created = const Uuid().v4();
    _data['device_id'] = created;
    return created;
  }

  @override
  bool get autoReconnectWs => (_data['auto_reconnect_ws'] as bool?) ?? true;

  @override
  Future<void> setAutoReconnectWs(bool value) async {
    _data['auto_reconnect_ws'] = value;
  }

  @override
  int get autoDownloadMaxMb => (_data['auto_download_max_mb'] as int?) ?? 15;

  @override
  Future<void> setAutoDownloadMaxMb(int maxMb) async {
    _data['auto_download_max_mb'] = maxMb.clamp(0, 100);
  }

  @override
  bool get runInBackground => (_data['run_in_background'] as bool?) ?? true;

  @override
  Future<void> setRunInBackground(bool value) async {
    _data['run_in_background'] = value;
  }

  @override
  bool get launchAtStartup => (_data['launch_at_startup'] as bool?) ?? true;

  @override
  Future<void> setLaunchAtStartup(bool value) async {
    _data['launch_at_startup'] = value;
  }

  @override
  bool get autoCheckUpdates => (_data['auto_check_updates'] as bool?) ?? true;

  @override
  Future<void> setAutoCheckUpdates(bool value) async {
    _data['auto_check_updates'] = value;
  }

  @override
  String get updateSourceName => (_data['update_source'] as String?) ?? 'lan';

  @override
  Future<void> setUpdateSourceName(String source) async {
    _data['update_source'] = source;
  }

  @override
  String get githubUpdateRepo =>
      (_data['github_update_repo'] as String?) ??
      AppBuildInfo.defaultGithubRepo;

  @override
  Future<void> setGithubUpdateRepo(String repo) async {
    _data['github_update_repo'] = repo.trim();
  }

  @override
  String get themeModeName => (_data['theme_mode'] as String?) ?? 'light';

  @override
  Future<void> setThemeModeName(String mode) async {
    _data['theme_mode'] = mode;
  }

  @override
  double get messageFontScale =>
      (_data['message_font_scale'] as num?)?.toDouble() ?? 1.0;

  @override
  Future<void> setMessageFontScale(double scale) async {
    _data['message_font_scale'] = scale.clamp(0.85, 1.35);
  }

  @override
  bool get compactConversationList =>
      (_data['compact_conversation_list'] as bool?) ?? false;

  @override
  Future<void> setCompactConversationList(bool value) async {
    _data['compact_conversation_list'] = value;
  }

  @override
  bool get enterToSend => (_data['enter_to_send'] as bool?) ?? true;

  @override
  Future<void> setEnterToSend(bool value) async {
    _data['enter_to_send'] = value;
  }

  @override
  bool get showRoomInfoByDefault =>
      (_data['show_room_info_default'] as bool?) ?? true;

  @override
  Future<void> setShowRoomInfoByDefault(bool value) async {
    _data['show_room_info_default'] = value;
  }

  @override
  bool get desktopNotificationsEnabled =>
      (_data['desktop_notifications'] as bool?) ?? true;

  @override
  Future<void> setDesktopNotificationsEnabled(bool value) async {
    _data['desktop_notifications'] = value;
  }

  @override
  bool get messageSoundEnabled => (_data['message_sound'] as bool?) ?? true;

  @override
  Future<void> setMessageSoundEnabled(bool value) async {
    _data['message_sound'] = value;
  }

  @override
  bool get urgentBypassMute => (_data['urgent_bypass_mute'] as bool?) ?? true;

  @override
  Future<void> setUrgentBypassMute(bool value) async {
    _data['urgent_bypass_mute'] = value;
  }

  @override
  bool get urgentRepeatAlert => (_data['urgent_repeat_alert'] as bool?) ?? true;

  @override
  Future<void> setUrgentRepeatAlert(bool value) async {
    _data['urgent_repeat_alert'] = value;
  }

  @override
  bool get hideMessagePreview =>
      (_data['hide_message_preview'] as bool?) ?? true;

  @override
  Future<void> setHideMessagePreview(bool value) async {
    _data['hide_message_preview'] = value;
  }

  @override
  bool get quietHoursEnabled =>
      (_data['quiet_hours_enabled'] as bool?) ?? false;

  @override
  Future<void> setQuietHoursEnabled(bool value) async {
    _data['quiet_hours_enabled'] = value;
  }

  @override
  int get quietStartHour => (_data['quiet_start_hour'] as int?) ?? 22;

  @override
  Future<void> setQuietStartHour(int hour) async {
    _data['quiet_start_hour'] = hour.clamp(0, 23);
  }

  @override
  int get quietEndHour => (_data['quiet_end_hour'] as int?) ?? 6;

  @override
  Future<void> setQuietEndHour(int hour) async {
    _data['quiet_end_hour'] = hour.clamp(0, 23);
  }

  @override
  bool get autoMuteOnGroupCall =>
      (_data['auto_mute_group_call'] as bool?) ?? true;

  @override
  Future<void> setAutoMuteOnGroupCall(bool value) async {
    _data['auto_mute_group_call'] = value;
  }

  @override
  bool get autoCameraOffOnCall =>
      (_data['auto_camera_off_call'] as bool?) ?? false;

  @override
  Future<void> setAutoCameraOffOnCall(bool value) async {
    _data['auto_camera_off_call'] = value;
  }

  @override
  bool get callRingtoneEnabled => (_data['call_ringtone'] as bool?) ?? true;

  @override
  Future<void> setCallRingtoneEnabled(bool value) async {
    _data['call_ringtone'] = value;
  }

  @override
  String get videoQuality =>
      (_data['call_video_quality'] as String?) ?? 'hd720';

  @override
  Future<void> setVideoQuality(String quality) async {
    _data['call_video_quality'] = quality;
  }

  @override
  bool get noiseSuppressionEnabled =>
      (_data['noise_suppression'] as bool?) ?? true;

  @override
  Future<void> setNoiseSuppressionEnabled(bool value) async {
    _data['noise_suppression'] = value;
  }

  @override
  int get autoLockMinutes => (_data['auto_lock_minutes'] as int?) ?? 15;

  @override
  Future<void> setAutoLockMinutes(int minutes) async {
    _data['auto_lock_minutes'] = minutes.clamp(1, 120);
  }

  @override
  bool get quickLockPinEnabled =>
      (_data['quick_lock_pin_enabled'] as bool?) ?? false;

  @override
  Future<void> setQuickLockPinEnabled(bool value) async {
    _data['quick_lock_pin_enabled'] = value;
  }

  @override
  String get quickLockPin => (_data['quick_lock_pin'] as String?) ?? '';

  @override
  String _hashPin(String rawPin) {
    final salt = getOrCreateDeviceId();
    final digest = sha256.convert(utf8.encode('$salt:${rawPin.trim()}'));
    return 'sha256:$digest';
  }

  @override
  Future<void> setQuickLockPin(String pin) async {
    final trimmed = pin.trim();
    if (trimmed.isEmpty) {
      _data['quick_lock_pin'] = '';
      return;
    }
    _data['quick_lock_pin'] =
        trimmed.startsWith('sha256:') ? trimmed : _hashPin(trimmed);
  }

  @override
  bool verifyQuickLockPin(String input) {
    final stored = quickLockPin;
    if (stored.isEmpty) return true;
    final trimmed = input.trim();
    if (stored.startsWith('sha256:')) {
      return _hashPin(trimmed) == stored;
    }
    if (trimmed == stored) {
      _data['quick_lock_pin'] = _hashPin(trimmed);
      return true;
    }
    return false;
  }

  @override
  bool get wipeLocalDataOnShiftLogout =>
      (_data['wipe_on_shift_logout'] as bool?) ?? true;

  @override
  Future<void> setWipeLocalDataOnShiftLogout(bool value) async {
    _data['wipe_on_shift_logout'] = value;
  }

  @override
  bool get confirmBeforeUrgentSend =>
      (_data['confirm_urgent_send'] as bool?) ?? false;

  @override
  Future<void> setConfirmBeforeUrgentSend(bool value) async {
    _data['confirm_urgent_send'] = value;
  }

  // Auth session & remembered credentials
  @override
  bool get keepSignedIn => (_data['keep_signed_in'] as bool?) ?? true;

  @override
  Future<void> setKeepSignedIn(bool value) async {
    _data['keep_signed_in'] = value;
  }

  @override
  bool get rememberCredentials =>
      (_data['remember_credentials'] as bool?) ?? false;

  @override
  Future<void> setRememberCredentials(bool value) async {
    _data['remember_credentials'] = value;
  }

  @override
  String get savedEmployeeCode =>
      (_data['saved_employee_code'] as String?) ?? '';

  @override
  String get savedPassword => '';

  @override
  bool get hasSavedCredentials =>
      rememberCredentials && savedEmployeeCode.isNotEmpty;

  @override
  Future<void> saveCredentials({
    required String employeeCode,
    required String password,
  }) async {
    _data['remember_credentials'] = true;
    _data['saved_employee_code'] = employeeCode.trim().toUpperCase();
    _data.remove('saved_password');
  }

  @override
  Future<void> clearSavedCredentials() async {
    _data['remember_credentials'] = false;
    _data.remove('saved_employee_code');
    _data.remove('saved_password');
  }

  @override
  String get savedAccessToken => (_data['saved_access_token'] as String?) ?? '';

  @override
  String get savedRefreshToken =>
      (_data['saved_refresh_token'] as String?) ?? '';

  @override
  bool get savedSessionIsLive =>
      (_data['saved_session_is_live'] as bool?) ?? false;

  @override
  String get savedSessionUserJson =>
      (_data['saved_session_user_json'] as String?) ?? '';

  @override
  bool get hasSavedSession => savedSessionUserJson.isNotEmpty;

  @override
  Future<void> saveAuthSession({
    required StaffUser user,
    required bool isLiveServerMode,
    String? accessToken,
    String? refreshToken,
  }) async {
    _data['saved_session_user_json'] = jsonEncode(user.toJson());
    _data['saved_session_is_live'] = isLiveServerMode;
    _data['saved_access_token'] = accessToken ?? '';
    _data['saved_refresh_token'] = refreshToken ?? '';
  }

  @override
  Future<void> updateSavedSessionUser(StaffUser user) async {
    if (!hasSavedSession) return;
    _data['saved_session_user_json'] = jsonEncode(user.toJson());
  }

  @override
  StaffUser? loadSavedSessionUser() {
    final raw = savedSessionUserJson;
    if (raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return StaffUser.fromJson(decoded);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clearSavedSession() async {
    _data.remove('saved_access_token');
    _data.remove('saved_refresh_token');
    _data.remove('saved_session_is_live');
    _data.remove('saved_session_user_json');
  }

  @override
  bool isConversationMuted(String conversationId) =>
      (_data['muted_conv_$conversationId'] as bool?) ?? false;

  @override
  Future<void> setConversationMuted(String conversationId, bool muted) async {
    if (!muted) {
      _data.remove('muted_conv_$conversationId');
    } else {
      _data['muted_conv_$conversationId'] = true;
    }
  }

  @override
  Set<String> get mutedConversationIds => _data.keys
      .where((k) => k.startsWith('muted_conv_') && _data[k] == true)
      .map((k) => k.substring('muted_conv_'.length))
      .toSet();

  @override
  String getDraft(String conversationId) =>
      (_data['draft_$conversationId'] as String?) ?? '';

  @override
  Future<void> setDraft(String conversationId, String text) async {
    if (text.isEmpty) {
      _data.remove('draft_$conversationId');
    } else {
      _data['draft_$conversationId'] = text;
    }
  }

  @override
  Future<int> clearAllDrafts() async {
    final keysToDelete = _data.keys
        .where((k) => k.startsWith('draft_'))
        .toList();
    for (final k in keysToDelete) {
      _data.remove(k);
    }
    return keysToDelete.length;
  }

  @override
  Future<void> resetUserSettingsPreservingNetwork() async {
    _data.removeWhere(
      (k, _) =>
          !AppPreferences._preservedOnResetKeys.contains(k) &&
          !k.startsWith('draft_'),
    );
  }

  @override
  Future<void> clearAllForShiftLogout() async {
    final preserveCredentials = rememberCredentials;
    _data.removeWhere((k, _) {
      if (k == 'lan_server_url' ||
          k == 'device_id' ||
          k == 'run_in_background' ||
          k == 'launch_at_startup' ||
          k == 'auto_check_updates' ||
          k == 'update_source' ||
          k == 'github_update_repo' ||
          k == 'keep_signed_in' ||
          k == 'remember_credentials') {
        return false;
      }
      if (preserveCredentials &&
          (k == 'saved_employee_code' || k == 'saved_password')) {
        return false;
      }
      return true;
    });
  }
}
