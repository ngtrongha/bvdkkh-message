import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path/path.dart' as p;
import '../../../core/services/app_storage_paths.dart';

import '../../auth/providers/auth_providers.dart';
import 'chat_providers.dart';

/// In-memory & temp-file cache for downloaded chat attachments (`image`, `file`, `voice`).
class MediaCacheController extends Notifier<Map<String, Uint8List>> {
  final Set<String> _inFlight = <String>{};
  final Map<String, String> _tempPaths = <String, String>{};

  @override
  Map<String, Uint8List> build() => const <String, Uint8List>{};

  void setBytes(String attachmentId, Uint8List bytes) {
    state = {...state, attachmentId: bytes};
  }

  void setTempPath(String attachmentId, String path) {
    _tempPaths[attachmentId] = path;
  }

  String? tempPathOf(String attachmentId) => _tempPaths[attachmentId];

  Future<Uint8List?> ensureLoaded(String attachmentId) async {
    final existing = state[attachmentId];
    if (existing != null) return existing;
    if (_inFlight.contains(attachmentId)) return null;

    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) return null;

    _inFlight.add(attachmentId);
    try {
      final prefs = ref.read(appPreferencesProvider);
      final bytes = await ref
          .read(hospitalApiClientProvider)
          .downloadMediaContent(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            attachmentId: attachmentId,
          );
      if (!ref.mounted) return null;
      state = {...state, attachmentId: bytes};
      return bytes;
    } catch (_) {
      return null;
    } finally {
      _inFlight.remove(attachmentId);
    }
  }

  Future<String?> ensureTempFile(String attachmentId, String fileName) async {
    final cachedPath = _tempPaths[attachmentId];
    if (cachedPath != null && await File(cachedPath).exists()) {
      return cachedPath;
    }
    final mediaDir = await AppStoragePaths.mediaCacheDir();
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File(p.join(mediaDir.path, '${attachmentId}_$safeName'));

    // Prefer streaming directly to disk via native Rust core (zero Base64 bloat).
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      try {
        final prefs = ref.read(appPreferencesProvider);
        final ok = await ref
            .read(hospitalApiClientProvider)
            .downloadMediaToFile(
              baseUrl: prefs.lanServerUrl,
              accessToken: auth.accessToken!,
              attachmentId: attachmentId,
              destPath: file.path,
            );
        if (ok && await file.exists()) {
          _tempPaths[attachmentId] = file.path;
          return file.path;
        }
      } catch (_) {
        // Fall through to JSON Base64 download (e.g. DartFallbackRustCoreService).
      }
    }

    final bytes = await ensureLoaded(attachmentId);
    if (bytes == null) return null;
    try {
      await file.writeAsBytes(bytes, flush: true);
      _tempPaths[attachmentId] = file.path;
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<String?> saveAttachmentToDisk({
    required String suggestedName,
    String? attachmentId,
    String? localPath,
  }) async {
    Uint8List? bytes;
    if (localPath != null && await File(localPath).exists()) {
      bytes = await File(localPath).readAsBytes();
    } else if (attachmentId != null) {
      bytes = await ensureLoaded(attachmentId);
    }
    if (bytes == null) return null;

    final location = await getSaveLocation(suggestedName: suggestedName);
    if (location == null) return null;
    await File(location.path).writeAsBytes(bytes, flush: true);
    return location.path;
  }

  void clear() {
    state = const <String, Uint8List>{};
    _inFlight.clear();
    _tempPaths.clear();
  }

  Future<int> clearDiskCache() {
    clear();
    return AppStoragePaths.clearCacheFiles();
  }
}

final mediaCacheProvider =
    NotifierProvider<MediaCacheController, Map<String, Uint8List>>(
      MediaCacheController.new,
    );
