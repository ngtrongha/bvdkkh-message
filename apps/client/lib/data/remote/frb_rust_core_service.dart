import 'dart:typed_data';

import 'frb/api.dart' as frb_api;
import 'frb/frb_generated.dart';
import 'rust_core_service.dart';

/// Real native Rust FFI implementation powered by `flutter_rust_bridge` v2.13.0.
final class FrbRustCoreService implements RustCoreService {
  const FrbRustCoreService();

  static Future<RustCoreService> initializeOrFallback() async {
    try {
      await RustLib.init();
      return const FrbRustCoreService();
    } catch (_) {
      return const DartFallbackRustCoreService();
    }
  }

  @override
  String ping() => frb_api.pingRustCore();

  @override
  String normalizeVietnameseForSearch(String input) =>
      frb_api.normalizeVietnameseForSearch(text: input);

  @override
  Future<String> hashFileSha256(String filePath) =>
      frb_api.hashFileSha256(path: filePath);

  @override
  Future<LanHttpResult> lanHttpRequest({
    required String method,
    required String url,
    String? bearerToken,
    String? bodyJson,
    Uint8List? pinnedCaPem,
  }) async {
    final resp = await frb_api.lanHttpRequest(
      method: method,
      url: url,
      bearerToken: bearerToken,
      bodyJson: bodyJson,
      pinnedCaPem: pinnedCaPem,
    );
    return LanHttpResult(statusCode: resp.statusCode, body: resp.body);
  }

  @override
  bool verifyEd25519Signature({
    required String publicKeyB64,
    required List<int> message,
    required String signatureB64,
  }) => frb_api.verifyEd25519Signature(
    publicKeyB64: publicKeyB64,
    message: message,
    signatureB64: signatureB64,
  );

  @override
  Future<LanHttpResult> lanHttpUploadFile({
    required String method,
    required String url,
    required String filePath,
    required String contentType,
    String? bearerToken,
    Uint8List? pinnedCaPem,
  }) async {
    final resp = await frb_api.lanHttpUploadFile(
      method: method,
      url: url,
      filePath: filePath,
      contentType: contentType,
      bearerToken: bearerToken,
      pinnedCaPem: pinnedCaPem,
    );
    return LanHttpResult(statusCode: resp.statusCode, body: resp.body);
  }

  @override
  Future<int> lanHttpDownloadFile({
    required String url,
    required String destPath,
    String? bearerToken,
    Uint8List? pinnedCaPem,
  }) => frb_api.lanHttpDownloadFile(
    url: url,
    destPath: destPath,
    bearerToken: bearerToken,
    pinnedCaPem: pinnedCaPem,
  );

  @override
  Stream<String> connectWsStream({
    required String wsUrl,
    required String bearerToken,
    Uint8List? pinnedCaPem,
  }) => frb_api.connectWsStream(
    wsUrl: wsUrl,
    bearerToken: bearerToken,
    pinnedCaPem: pinnedCaPem,
  );

  @override
  Future<void> wsSendEvent(String eventJson) =>
      frb_api.wsSendEvent(eventJson: eventJson);

  @override
  Future<void> wsUpdateToken(String bearerToken) =>
      frb_api.wsUpdateToken(bearerToken: bearerToken);

  @override
  Future<void> wsDisconnect() => frb_api.wsDisconnect();
}
