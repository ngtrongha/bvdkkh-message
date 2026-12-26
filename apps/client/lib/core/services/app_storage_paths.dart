import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Centralizes every runtime file path created by the BVDKKH-Message client.
///
/// On desktop platforms, all generated files are stored in `<exe_dir>/app_data/`
/// (avoiding `<exe_dir>/data/` which belongs to Flutter assets). If the
/// executable directory is read-only (e.g., `C:\Program Files\`), it falls back
/// to `<ApplicationSupportDir>/app_data/`.
abstract final class AppStoragePaths {
  static const String appDataFolderName = 'app_data';
  static const String prefsFolderName = 'prefs';
  static const String dbFolderName = 'db';
  static const String cacheFolderName = 'cache';
  static const String mediaCacheFolderName = 'media';
  static const String voiceCacheFolderName = 'voice';
  static const String updatesFolderName = 'updates';
  static const String logsFolderName = 'logs';
  static const String certsFolderName = 'certs';
  static const String pinnedCaFileName = 'ca.crt';
  static const String databaseFileName = 'bvdkkh_chat.db';

  static Directory? _cachedRoot;

  @visibleForTesting
  static String? debugOverrideRootPath;

  /// Synchronous accessor for the already-resolved root path (for diagnostics).
  static String? get cachedRootPath => debugOverrideRootPath ?? _cachedRoot?.path;

  @visibleForTesting
  static void resetCache() {
    _cachedRoot = null;
    debugOverrideRootPath = null;
  }

  static bool _isTestRunnerExecutable(
    String exePath, {
    required bool ignoreTestEnv,
  }) {
    if (!ignoreTestEnv && Platform.environment.containsKey('FLUTTER_TEST')) {
      return true;
    }
    final name = p.basename(exePath).toLowerCase();
    return name == 'flutter_tester' ||
        name == 'flutter_tester.exe' ||
        name == 'dart' ||
        name == 'dart.exe';
  }

  static Future<bool> _ensureWritable(Directory dir) async {
    try {
      await dir.create(recursive: true);
      final probe = File(
        p.join(
          dir.path,
          '.bvdkkh_write_probe_${pid}_${DateTime.now().microsecondsSinceEpoch}',
        ),
      );
      await probe.writeAsString('ok', flush: true);
      if (await probe.exists()) {
        await probe.delete();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<Directory> resolveRootDirectory({
    String? executablePathOverride,
    Future<Directory> Function()? fallbackSupportDirProvider,
    Future<bool> Function(Directory)? writabilityProbe,
  }) async {
    final overrideRoot = debugOverrideRootPath;
    if (overrideRoot != null) {
      final dir = Directory(overrideRoot);
      await dir.create(recursive: true);
      return dir;
    }

    final hasOverrides =
        executablePathOverride != null ||
        fallbackSupportDirProvider != null ||
        writabilityProbe != null;
    if (!hasOverrides && _cachedRoot != null) {
      return _cachedRoot!;
    }

    final exePath = executablePathOverride ?? Platform.resolvedExecutable;
    final isDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    final isTestRunner = _isTestRunnerExecutable(
      exePath,
      ignoreTestEnv: executablePathOverride != null,
    );

    if (isDesktop && !isTestRunner) {
      final candidate = Directory(p.join(p.dirname(exePath), appDataFolderName));
      final probeFn = writabilityProbe ?? _ensureWritable;
      if (await probeFn(candidate)) {
        if (!hasOverrides) {
          _cachedRoot = candidate;
        }
        return candidate;
      }
    }

    if (isTestRunner && fallbackSupportDirProvider == null) {
      final testDir = Directory(
        p.join(Directory.systemTemp.path, 'bvdkkh_message_test_data'),
      );
      await testDir.create(recursive: true);
      if (!hasOverrides) {
        _cachedRoot = testDir;
      }
      return testDir;
    }

    final supportDir =
        await (fallbackSupportDirProvider ?? getApplicationSupportDirectory)();
    final fallback = Directory(p.join(supportDir.path, appDataFolderName));
    await fallback.create(recursive: true);
    if (!hasOverrides) {
      _cachedRoot = fallback;
    }
    return fallback;
  }

  static Future<Directory> _ensureSubdir(List<String> segments) async {
    final root = await resolveRootDirectory();
    final dir = Directory(p.joinAll([root.path, ...segments]));
    await dir.create(recursive: true);
    return dir;
  }

  static Future<Directory> prefsDir() => _ensureSubdir([prefsFolderName]);

  static Future<Directory> databaseDir() => _ensureSubdir([dbFolderName]);

  static Future<File> databaseFile() async {
    final dir = await databaseDir();
    return File(p.join(dir.path, databaseFileName));
  }

  static Future<Directory> mediaCacheDir() =>
      _ensureSubdir([cacheFolderName, mediaCacheFolderName]);

  static Future<Directory> voiceCacheDir() =>
      _ensureSubdir([cacheFolderName, voiceCacheFolderName]);

  static Future<Directory> updatesDir() => _ensureSubdir([updatesFolderName]);

  static Future<Directory> logsDir() => _ensureSubdir([logsFolderName]);

  static Future<Directory> certsDir() => _ensureSubdir([certsFolderName]);

  static Future<File> pinnedCaFile() async {
    final dir = await certsDir();
    return File(p.join(dir.path, pinnedCaFileName));
  }

  /// Deletes cached files inside `cache/media` and `cache/voice` without
  /// touching `prefs/` or `db/`. Returns the number of deleted entries.
  static Future<int> clearCacheFiles() async {
    var removed = 0;
    final dirs = [await mediaCacheDir(), await voiceCacheDir()];
    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(followLinks: false)) {
        try {
          if (entity is File) {
            await entity.delete();
            removed++;
          } else if (entity is Directory) {
            await entity.delete(recursive: true);
            removed++;
          }
        } catch (_) {
          // Ignore individual locked files (e.g. currently playing audio).
        }
      }
    }
    return removed;
  }

  /// Deletes stale files older than [maxAge] inside `cache/media`,
  /// `cache/voice`, and `updates/`. Returns the number of deleted files.
  static Future<int> pruneOldCacheFiles({
    Duration maxAge = const Duration(days: 7),
    DateTime? now,
  }) async {
    final cutoff = (now ?? DateTime.now()).subtract(maxAge);
    var removed = 0;
    final dirs = [
      await mediaCacheDir(),
      await voiceCacheDir(),
      await updatesDir(),
    ];
    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        try {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete();
            removed++;
          }
        } catch (_) {
          // Ignore locked or inaccessible files.
        }
      }
    }
    return removed;
  }
}
