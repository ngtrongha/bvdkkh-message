import '../../settings/providers/settings_providers.dart';

enum WindowsInstallMode { innoSetup, msi, portableZip }

final class ReleaseArtifact {
  const ReleaseArtifact({
    required this.filename,
    required this.url,
    required this.sha256,
    this.sizeBytes = 0,
  });

  final String filename;
  final String url;
  final String sha256;
  final int sizeBytes;

  static ReleaseArtifact? fromJsonMap(
    Map<String, dynamic>? json, {
    String? baseUrl,
  }) {
    if (json == null) return null;
    final filename = (json['filename'] as String?)?.trim() ?? '';
    final rawUrl = (json['url'] as String?)?.trim() ?? '';
    if (filename.isEmpty || rawUrl.isEmpty) return null;
    final sha256 = (json['sha256'] as String?)?.trim().toLowerCase() ?? '';
    final size = (json['size_bytes'] as num?)?.toInt() ??
        (json['size'] as num?)?.toInt() ??
        0;
    return ReleaseArtifact(
      filename: filename,
      url: _resolveUrl(rawUrl, baseUrl),
      sha256: sha256,
      sizeBytes: size,
    );
  }

  static String _resolveUrl(String rawUrl, String? baseUrl) {
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    if (baseUrl == null || baseUrl.trim().isEmpty) {
      return rawUrl;
    }
    final normalizedBase = baseUrl.trim().endsWith('/')
        ? baseUrl.trim().substring(0, baseUrl.trim().length - 1)
        : baseUrl.trim();
    final normalizedPath = rawUrl.startsWith('/') ? rawUrl : '/$rawUrl';
    return '$normalizedBase$normalizedPath';
  }
}

final class AppReleaseInfo {
  const AppReleaseInfo({
    required this.version,
    required this.buildNumber,
    required this.tag,
    required this.source,
    this.publishedAt,
    this.releaseNotes = '',
    this.signature = '',
    this.exe,
    this.msi,
    this.zip,
  });

  final String version;
  final int buildNumber;
  final String tag;
  final UpdateSource source;
  final DateTime? publishedAt;
  final String releaseNotes;
  final String signature;
  final ReleaseArtifact? exe;
  final ReleaseArtifact? msi;
  final ReleaseArtifact? zip;

  bool get hasAnyArtifact => exe != null || msi != null || zip != null;

  /// Canonical deterministic string signed by the offline Ed25519 release key.
  String canonicalSignaturePayload() {
    String fmt(ReleaseArtifact? a) =>
        a == null ? '' : '${a.filename}:${a.sha256.toLowerCase()}:${a.sizeBytes}';
    return [
      version,
      '$buildNumber',
      tag,
      fmt(exe),
      fmt(msi),
      fmt(zip),
    ].join('|');
  }

  static AppReleaseInfo? fromManifestJson(
    Map<String, dynamic> json, {
    required UpdateSource source,
    String? baseUrl,
  }) {
    final rawVersion = (json['version'] as String?)?.trim() ?? '';
    if (rawVersion.isEmpty) return null;
    final cleanVersion = rawVersion.startsWith('v') || rawVersion.startsWith('V')
        ? rawVersion.substring(1)
        : rawVersion;
    final buildNumber = (json['build_number'] as num?)?.toInt() ?? 0;
    final tag = (json['tag'] as String?)?.trim().isNotEmpty == true
        ? (json['tag'] as String).trim()
        : 'v$cleanVersion';
    final publishedRaw = (json['published_at'] as String?)?.trim();
    final publishedAt =
        publishedRaw == null ? null : DateTime.tryParse(publishedRaw);
    final releaseNotes = (json['release_notes'] as String?) ?? '';
    final signature = (json['signature'] as String?)?.trim() ?? '';

    final artifacts = json['artifacts'] as Map<String, dynamic>?;
    return AppReleaseInfo(
      version: cleanVersion,
      buildNumber: buildNumber,
      tag: tag,
      source: source,
      publishedAt: publishedAt,
      releaseNotes: releaseNotes,
      signature: signature,
      exe: ReleaseArtifact.fromJsonMap(
        artifacts?['windows_exe'] as Map<String, dynamic>?,
        baseUrl: baseUrl,
      ),
      msi: ReleaseArtifact.fromJsonMap(
        artifacts?['windows_msi'] as Map<String, dynamic>?,
        baseUrl: baseUrl,
      ),
      zip: ReleaseArtifact.fromJsonMap(
        artifacts?['windows_zip'] as Map<String, dynamic>?,
        baseUrl: baseUrl,
      ),
    );
  }

  static AppReleaseInfo? fromGithubReleaseJson(
    Map<String, dynamic> json, {
    Map<String, String> sha256ByFilename = const <String, String>{},
  }) {
    final rawTag = (json['tag_name'] as String?)?.trim() ?? '';
    if (rawTag.isEmpty) return null;
    final cleanVersion = rawTag.startsWith('v') || rawTag.startsWith('V')
        ? rawTag.substring(1)
        : rawTag;
    final publishedRaw = (json['published_at'] as String?)?.trim();
    final publishedAt =
        publishedRaw == null ? null : DateTime.tryParse(publishedRaw);
    final releaseNotes = (json['body'] as String?) ?? '';
    final assetsRaw = json['assets'] as List<dynamic>? ?? const <dynamic>[];

    ReleaseArtifact? exe;
    ReleaseArtifact? msi;
    ReleaseArtifact? zip;

    for (final entry in assetsRaw) {
      if (entry is! Map<String, dynamic>) continue;
      final name = (entry['name'] as String?)?.trim() ?? '';
      final url = (entry['browser_download_url'] as String?)?.trim() ?? '';
      final size = (entry['size'] as num?)?.toInt() ?? 0;
      if (name.isEmpty || url.isEmpty) continue;
      final lower = name.toLowerCase();
      final digest = sha256ByFilename[name] ??
          sha256ByFilename[lower] ??
          '';
      final artifact = ReleaseArtifact(
        filename: name,
        url: url,
        sha256: digest,
        sizeBytes: size,
      );
      if (lower.endsWith('.exe')) {
        exe ??= artifact;
      } else if (lower.endsWith('.msi')) {
        msi ??= artifact;
      } else if (lower.endsWith('.zip')) {
        zip ??= artifact;
      }
    }

    return AppReleaseInfo(
      version: cleanVersion,
      buildNumber: 0,
      tag: rawTag,
      source: UpdateSource.github,
      publishedAt: publishedAt,
      releaseNotes: releaseNotes,
      exe: exe,
      msi: msi,
      zip: zip,
    );
  }

  /// Parses standard `sha256sum` lines (`<64-hex>  <filename>` or `<64-hex> *<filename>`).
  static Map<String, String> parseSha256Sums(String raw) {
    final result = <String, String>{};
    final linePattern = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+)$');
    for (final rawLine in raw.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final match = linePattern.firstMatch(line);
      if (match == null) continue;
      final digest = match.group(1)!.toLowerCase();
      final filename = match.group(2)!.trim();
      if (filename.isNotEmpty) {
        result[filename] = digest;
        result[filename.toLowerCase()] = digest;
      }
    }
    return result;
  }
}
