import 'dart:typed_data';

class LanHttpResult {
  const LanHttpResult({required this.statusCode, required this.body});

  final int statusCode;
  final String body;
}

/// Contract mirroring `crates/client_core/src/api/mod.rs`.
/// Production Windows runtime uses `FrbRustCoreService`; headless unit/widget
/// tests use `DartFallbackRustCoreService`.
abstract interface class RustCoreService {
  String ping();

  String normalizeVietnameseForSearch(String input);

  Future<String> hashFileSha256(String filePath);

  Future<LanHttpResult> lanHttpRequest({
    required String method,
    required String url,
    String? bearerToken,
    String? bodyJson,
    Uint8List? pinnedCaPem,
  });

  bool verifyEd25519Signature({
    required String publicKeyB64,
    required List<int> message,
    required String signatureB64,
  });

  Future<LanHttpResult> lanHttpUploadFile({
    required String method,
    required String url,
    required String filePath,
    required String contentType,
    String? bearerToken,
    Uint8List? pinnedCaPem,
  });

  Future<int> lanHttpDownloadFile({
    required String url,
    required String destPath,
    String? bearerToken,
    Uint8List? pinnedCaPem,
  });

  Stream<String> connectWsStream({
    required String wsUrl,
    required String bearerToken,
    Uint8List? pinnedCaPem,
  });

  Future<void> wsSendEvent(String eventJson);

  Future<void> wsUpdateToken(String bearerToken);

  Future<void> wsDisconnect();
}

/// Pure-Dart fallback adapter used in headless unit/widget tests
/// or if native `client_core.dll` is unavailable.
final class DartFallbackRustCoreService implements RustCoreService {
  const DartFallbackRustCoreService();

  static const Map<String, String> _vietnameseMap = {
    'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
    'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
    'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
    'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
    'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
    'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
    'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
    'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
    'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
    'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
    'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
    'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
    'đ': 'd',
  };

  @override
  String ping() => 'bvdkkh_client_core_fallback/0.1.0';

  @override
  String normalizeVietnameseForSearch(String input) {
    final buffer = StringBuffer();
    var prevSpace = true;

    for (final rune in input.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      if (rune >= 0x0300 && rune <= 0x036F) {
        continue;
      }
      final mapped = _vietnameseMap[ch] ?? ch;
      final isAsciiAlphaNum =
          (mapped.codeUnitAt(0) >= 97 && mapped.codeUnitAt(0) <= 122) ||
          (mapped.codeUnitAt(0) >= 48 && mapped.codeUnitAt(0) <= 57);
      if (mapped.length == 1 && isAsciiAlphaNum) {
        buffer.write(mapped);
        prevSpace = false;
      } else if (!prevSpace) {
        buffer.write(' ');
        prevSpace = true;
      }
    }

    return buffer.toString().trim();
  }

  @override
  Future<String> hashFileSha256(String filePath) async =>
      throw UnsupportedError('hashFileSha256 requires native Rust client_core');

  @override
  Future<LanHttpResult> lanHttpRequest({
    required String method,
    required String url,
    String? bearerToken,
    String? bodyJson,
    Uint8List? pinnedCaPem,
  }) async =>
      throw UnsupportedError('lanHttpRequest requires native Rust client_core');

  @override
  bool verifyEd25519Signature({
    required String publicKeyB64,
    required List<int> message,
    required String signatureB64,
  }) => false;

  @override
  Future<LanHttpResult> lanHttpUploadFile({
    required String method,
    required String url,
    required String filePath,
    required String contentType,
    String? bearerToken,
    Uint8List? pinnedCaPem,
  }) async =>
      throw UnsupportedError('lanHttpUploadFile requires native Rust client_core');

  @override
  Future<int> lanHttpDownloadFile({
    required String url,
    required String destPath,
    String? bearerToken,
    Uint8List? pinnedCaPem,
  }) async =>
      throw UnsupportedError('lanHttpDownloadFile requires native Rust client_core');

  @override
  Stream<String> connectWsStream({
    required String wsUrl,
    required String bearerToken,
    Uint8List? pinnedCaPem,
  }) => const Stream.empty();

  @override
  Future<void> wsSendEvent(String eventJson) async {}

  @override
  Future<void> wsUpdateToken(String bearerToken) async {}

  @override
  Future<void> wsDisconnect() async {}
}
