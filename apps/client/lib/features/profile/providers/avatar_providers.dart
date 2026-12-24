import 'dart:typed_data';

import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../auth/providers/auth_providers.dart';
import '../../chat/providers/chat_providers.dart';

/// In-memory avatar image cache keyed by `"$userId:$avatarVersion"`.
class AvatarCacheController extends Notifier<Map<String, Uint8List>> {
  final Set<String> _inFlight = <String>{};

  @override
  Map<String, Uint8List> build() => const <String, Uint8List>{};

  static String cacheKey(String userId, int avatarVersion) =>
      '$userId:$avatarVersion';

  Uint8List? getBytes(String userId, int avatarVersion) {
    if (avatarVersion <= 0) return null;
    return state[cacheKey(userId, avatarVersion)];
  }

  void setBytes(String userId, int avatarVersion, Uint8List bytes) {
    final next = Map<String, Uint8List>.from(state);
    next.removeWhere((k, _) => k.startsWith('$userId:'));
    next[cacheKey(userId, avatarVersion)] = bytes;
    state = next;
  }

  void evictUser(String userId) {
    if (!state.keys.any((k) => k.startsWith('$userId:'))) return;
    final next = Map<String, Uint8List>.from(state)
      ..removeWhere((k, _) => k.startsWith('$userId:'));
    state = next;
  }

  void clearAll() {
    _inFlight.clear();
    state = const <String, Uint8List>{};
  }

  Future<void> ensureLoaded(String userId, int avatarVersion) async {
    if (avatarVersion <= 0) return;
    final key = cacheKey(userId, avatarVersion);
    if (state.containsKey(key) || _inFlight.contains(key)) return;

    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) return;

    _inFlight.add(key);
    try {
      final prefs = ref.read(appPreferencesProvider);
      final bytes = await ref
          .read(hospitalApiClientProvider)
          .fetchUserAvatar(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            userId: userId,
          );
      if (bytes != null && ref.mounted) {
        setBytes(userId, avatarVersion, bytes);
      }
    } catch (_) {
      // Leave uncached so UI falls back to initials gracefully.
    } finally {
      _inFlight.remove(key);
    }
  }
}

final avatarCacheProvider =
    NotifierProvider<AvatarCacheController, Map<String, Uint8List>>(
      AvatarCacheController.new,
    );
