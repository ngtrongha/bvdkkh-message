import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:hospital_chat/core/services/app_storage_paths.dart';
import 'package:hospital_chat/data/local/preferences/app_preferences.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempSandbox;

  setUp(() async {
    AppStoragePaths.resetCache();
    tempSandbox = await Directory.systemTemp.createTemp('bvdkkh_paths_test_');
  });

  tearDown(() async {
    try {
      await Hive.close();
    } catch (_) {}
    AppStoragePaths.resetCache();
    if (await tempSandbox.exists()) {
      await tempSandbox.delete(recursive: true);
    }
  });

  test(
    'portable desktop resolution places all subdirs under <exe_dir>/app_data',
    () async {
      final exeDir = Directory(p.join(tempSandbox.path, 'app_bin'));
      await exeDir.create(recursive: true);
      final fakeExe = p.join(exeDir.path, 'BVDKKH-Message.exe');

      final root = await AppStoragePaths.resolveRootDirectory(
        executablePathOverride: fakeExe,
        fallbackSupportDirProvider: () async =>
            Directory(p.join(tempSandbox.path, 'fallback_appdata')),
      );
      expect(
        root.path,
        equals(p.join(exeDir.path, AppStoragePaths.appDataFolderName)),
      );

      AppStoragePaths.debugOverrideRootPath = root.path;
      expect(
        (await AppStoragePaths.prefsDir()).path,
        equals(p.join(root.path, 'prefs')),
      );
      expect(
        (await AppStoragePaths.databaseFile()).path,
        equals(p.join(root.path, 'db', 'bvdkkh_chat.db')),
      );
      expect(
        (await AppStoragePaths.mediaCacheDir()).path,
        equals(p.join(root.path, 'cache', 'media')),
      );
      expect(
        (await AppStoragePaths.voiceCacheDir()).path,
        equals(p.join(root.path, 'cache', 'voice')),
      );
    },
  );

  test(
    'read-only executable directory falls back to <supportDir>/app_data',
    () async {
      final fakeExe = p.join(
        tempSandbox.path,
        'ProgramFiles',
        'BVDKKH-Message.exe',
      );
      final fallbackBase = Directory(p.join(tempSandbox.path, 'roaming'));

      final root = await AppStoragePaths.resolveRootDirectory(
        executablePathOverride: fakeExe,
        writabilityProbe: (_) async => false,
        fallbackSupportDirProvider: () async => fallbackBase,
      );

      expect(
        root.path,
        equals(p.join(fallbackBase.path, AppStoragePaths.appDataFolderName)),
      );
      expect(await root.exists(), isTrue);
    },
  );

  test(
    'AppPreferences writes bvdkkh_prefs.hive strictly inside <root>/prefs',
    () async {
      final rootPath = p.join(tempSandbox.path, 'portable', 'app_data');
      AppStoragePaths.debugOverrideRootPath = rootPath;

      final prefs = await AppPreferences.open(encrypted: false);
      await prefs.setLanServerUrl('http://10.0.2.251:8080');
      await prefs.setDraft('room-1', 'xin chao');

      final hiveFile = File(p.join(rootPath, 'prefs', 'bvdkkh_prefs.hive'));
      expect(await hiveFile.exists(), isTrue);
      expect(prefs.lanServerUrl, 'http://10.0.2.251:8080');
      expect(prefs.getDraft('room-1'), 'xin chao');
    },
  );

  test(
    'clearCacheFiles deletes media and voice caches while preserving prefs and db',
    () async {
      final rootPath = p.join(tempSandbox.path, 'cleanup', 'app_data');
      AppStoragePaths.debugOverrideRootPath = rootPath;

      final prefsFile = File(
        p.join((await AppStoragePaths.prefsDir()).path, 'bvdkkh_prefs.hive'),
      );
      final dbFile = await AppStoragePaths.databaseFile();
      final mediaFile = File(
        p.join((await AppStoragePaths.mediaCacheDir()).path, 'sample.png'),
      );
      final voiceFile = File(
        p.join((await AppStoragePaths.voiceCacheDir()).path, 'note.wav'),
      );

      await prefsFile.writeAsString('prefs');
      await dbFile.writeAsString('db');
      await mediaFile.writeAsString('img');
      await voiceFile.writeAsString('wav');

      final removed = await AppStoragePaths.clearCacheFiles();
      expect(removed, equals(2));
      expect(await mediaFile.exists(), isFalse);
      expect(await voiceFile.exists(), isFalse);
      expect(await prefsFile.exists(), isTrue);
      expect(await dbFile.exists(), isTrue);
    },
  );
}
