import 'dart:async';
import 'dart:io';

import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/config/app_build_info.dart';
import '../../../core/services/app_storage_paths.dart';
import '../../../core/services/client_log_service.dart';
import '../../../core/services/desktop_notification_service.dart';
import '../../../core/services/desktop_system_service.dart';
import '../../chat/providers/chat_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../models/app_release_info.dart';
import '../services/app_updater_service.dart';

enum UpdateStage {
  idle,
  checking,
  downloading,
  verifying,
  readyToInstall,
  installing,
  upToDate,
  error,
}

final class UpdateState {
  const UpdateState({
    this.stage = UpdateStage.idle,
    this.availableRelease,
    this.selectedArtifact,
    this.downloadedFilePath,
    this.verifiedSha256,
    this.downloadProgress = 0.0,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.errorMessage,
    this.bannerDismissed = false,
    this.lastCheckedAt,
  });

  final UpdateStage stage;
  final AppReleaseInfo? availableRelease;
  final ReleaseArtifact? selectedArtifact;
  final String? downloadedFilePath;
  final String? verifiedSha256;
  final double downloadProgress;
  final int receivedBytes;
  final int totalBytes;
  final String? errorMessage;
  final bool bannerDismissed;
  final DateTime? lastCheckedAt;

  bool get isBusy =>
      stage == UpdateStage.checking ||
      stage == UpdateStage.downloading ||
      stage == UpdateStage.verifying ||
      stage == UpdateStage.installing;

  UpdateState copyWith({
    UpdateStage? stage,
    AppReleaseInfo? availableRelease,
    ReleaseArtifact? selectedArtifact,
    String? downloadedFilePath,
    String? verifiedSha256,
    double? downloadProgress,
    int? receivedBytes,
    int? totalBytes,
    String? errorMessage,
    bool? bannerDismissed,
    DateTime? lastCheckedAt,
    bool clearError = false,
    bool clearRelease = false,
  }) {
    return UpdateState(
      stage: stage ?? this.stage,
      availableRelease:
          clearRelease ? null : (availableRelease ?? this.availableRelease),
      selectedArtifact:
          clearRelease ? null : (selectedArtifact ?? this.selectedArtifact),
      downloadedFilePath:
          clearRelease ? null : (downloadedFilePath ?? this.downloadedFilePath),
      verifiedSha256:
          clearRelease ? null : (verifiedSha256 ?? this.verifiedSha256),
      downloadProgress: downloadProgress ?? this.downloadProgress,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      bannerDismissed: bannerDismissed ?? this.bannerDismissed,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

final appUpdaterServiceProvider = Provider<AppUpdaterService>((ref) {
  final prefs = ref.watch(appPreferencesProvider);
  final rustCore = ref.watch(rustCoreServiceProvider);
  return AppUpdaterService(
    pinnedCaPem: prefs.cachedPinnedCaPem,
    verifySignature: rustCore.verifyEd25519Signature,
  );
});

class UpdaterController extends Notifier<UpdateState> {
  Timer? _initialTimer;
  Timer? _periodicTimer;
  bool _scheduleStarted = false;

  @override
  UpdateState build() {
    ref.onDispose(() {
      _initialTimer?.cancel();
      _periodicTimer?.cancel();
    });
    return const UpdateState();
  }

  void startBackgroundSchedule() {
    if (_scheduleStarted) return;
    if (Platform.environment.containsKey('FLUTTER_TEST') || !Platform.isWindows) {
      return;
    }
    _scheduleStarted = true;

    _initialTimer = Timer(const Duration(seconds: 15), () {
      if (!ref.mounted) return;
      if (ref.read(settingsControllerProvider).autoCheckUpdates) {
        checkForUpdates(manual: false);
      }
    });

    _periodicTimer = Timer.periodic(const Duration(hours: 4), (_) {
      if (!ref.mounted) return;
      if (ref.read(settingsControllerProvider).autoCheckUpdates) {
        checkForUpdates(manual: false);
      }
    });
  }

  Future<void> checkForUpdates({bool manual = false}) async {
    if (state.isBusy) return;
    final settings = ref.read(settingsControllerProvider);
    final service = ref.read(appUpdaterServiceProvider);

    state = state.copyWith(
      stage: UpdateStage.checking,
      clearError: true,
    );

    try {
      final release = await service.checkForUpdate(
        source: settings.updateSource,
        lanServerUrl: settings.lanServerUrl,
        githubRepo: settings.githubUpdateRepo,
        currentVersion: AppBuildInfo.version,
        currentBuildNumber: AppBuildInfo.buildNumber,
      );
      if (!ref.mounted) return;

      final now = DateTime.now();
      if (release == null) {
        state = state.copyWith(
          stage: manual ? UpdateStage.upToDate : UpdateStage.idle,
          lastCheckedAt: now,
          clearRelease: true,
        );
        return;
      }

      final mode = service.detectInstallMode();
      final artifact = service.selectArtifact(release, mode);
      ClientLogService.instance.info(
        'updater',
        'Found release v${release.version} (mode=${mode.name}, artifact=${artifact?.filename ?? 'none'})',
      );
      if (artifact == null) {
        state = state.copyWith(
          stage: manual ? UpdateStage.error : UpdateStage.idle,
          lastCheckedAt: now,
          errorMessage: manual
              ? 'Không tìm thấy gói cài đặt Windows phù hợp cho phiên bản v${release.version}.'
              : null,
        );
        return;
      }

      state = state.copyWith(
        stage: UpdateStage.downloading,
        availableRelease: release,
        selectedArtifact: artifact,
        downloadProgress: 0.0,
        receivedBytes: 0,
        totalBytes: artifact.sizeBytes,
        lastCheckedAt: now,
        bannerDismissed: false,
        clearError: true,
      );

      final updatesDir = await AppStoragePaths.updatesDir();
      final downloaded = await service.downloadAndVerify(
        artifact: artifact,
        targetDir: updatesDir,
        onProgress: (received, total) {
          if (!ref.mounted) return;
          final effectiveTotal = total > 0 ? total : artifact.sizeBytes;
          final progress = effectiveTotal > 0
              ? (received / effectiveTotal).clamp(0.0, 1.0)
              : 0.0;
          state = state.copyWith(
            stage: UpdateStage.downloading,
            receivedBytes: received,
            totalBytes: effectiveTotal,
            downloadProgress: progress,
          );
        },
      );
      if (!ref.mounted) return;

      ClientLogService.instance.info(
        'updater',
        'Downloaded and verified ${downloaded.file.path} (sha256=${downloaded.sha256.substring(0, 12)})',
      );
      state = state.copyWith(
        stage: UpdateStage.readyToInstall,
        downloadedFilePath: downloaded.file.path,
        verifiedSha256: downloaded.sha256,
        downloadProgress: 1.0,
        bannerDismissed: false,
        clearError: true,
      );

      await ref
          .read(desktopNotificationServiceProvider)
          .showUpdateReadyNotification(
            settings: settings,
            version: release.version,
          );
      await ref
          .read(desktopSystemServiceProvider)
          .setTrayTooltip('BVDKKH-Message — Có bản cập nhật v${release.version}');
    } catch (err) {
      ClientLogService.instance.warn(
        'updater',
        'Update check/download failed (manual=$manual)',
        error: err,
      );
      if (!ref.mounted) return;
      final now = DateTime.now();
      if (manual) {
        state = state.copyWith(
          stage: UpdateStage.error,
          lastCheckedAt: now,
          errorMessage: _friendlyErrorMessage(err),
        );
      } else {
        state = state.copyWith(
          stage: UpdateStage.idle,
          lastCheckedAt: now,
          clearError: true,
        );
      }
    }
  }

  Future<String?> installDownloadedUpdate() async {
    final path = state.downloadedFilePath;
    if (path == null || path.isEmpty) {
      return 'Chưa có tệp cập nhật sẵn sàng để cài đặt.';
    }
    final file = File(path);
    if (!await file.exists()) {
      state = state.copyWith(
        stage: UpdateStage.error,
        errorMessage: 'Tệp cập nhật đã bị xóa. Vui lòng kiểm tra và tải lại.',
      );
      return state.errorMessage;
    }

    state = state.copyWith(stage: UpdateStage.installing, clearError: true);
    try {
      final service = ref.read(appUpdaterServiceProvider);
      final mode = service.detectInstallMode();
      ClientLogService.instance.info(
        'updater',
        'Launching updater for ${file.path} (mode=${mode.name}, pid=$pid)',
      );
      await ClientLogService.instance.flush();
      await service.applyUpdateAndRestart(
        downloadedFile: file,
        installMode: mode,
        requestAppQuit: () async {
          await ref.read(desktopSystemServiceProvider).quitApplication();
          if (Platform.isWindows &&
              !Platform.environment.containsKey('FLUTTER_TEST')) {
            Future<void>.delayed(
              const Duration(milliseconds: 600),
              () => exit(0),
            );
          }
        },
      );
      return null;
    } catch (err) {
      ClientLogService.instance.error(
        'updater',
        'Failed to launch updater',
        error: err,
      );
      if (!ref.mounted) return null;
      final msg = 'Không thể khởi chạy trình cập nhật: $err';
      state = state.copyWith(stage: UpdateStage.error, errorMessage: msg);
      return msg;
    }
  }

  void dismissBanner() {
    state = state.copyWith(bannerDismissed: true);
  }

  static String _friendlyErrorMessage(Object err) {
    if (err is UpdateVerificationException) return err.message;
    if (err is UpdateHttpException) return err.message;
    if (err is SocketException) {
      return 'Không thể kết nối tới nguồn cập nhật. Vui lòng kiểm tra mạng LAN hoặc địa chỉ kho GitHub.';
    }
    if (err is TimeoutException) {
      return 'Hết thời gian chờ khi kiểm tra cập nhật.';
    }
    return 'Lỗi khi kiểm tra cập nhật: $err';
  }
}

final updaterControllerProvider =
    NotifierProvider<UpdaterController, UpdateState>(UpdaterController.new);
