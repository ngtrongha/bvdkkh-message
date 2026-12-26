/// Build metadata injected via `--dart-define` during release builds.
abstract final class AppBuildInfo {
  static const String version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '0.1.0',
  );

  static const int buildNumber = int.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: 1,
  );

  static const String defaultGithubRepo = String.fromEnvironment(
    'GITHUB_REPO',
    defaultValue: 'ngtrongha/bvdkkh-message',
  );

  /// Optional base64/base64url Ed25519 public key used to verify signed
  /// `latest.json` release manifests on air-gapped LAN servers.
  static const String releaseSigningPublicKeyB64 = String.fromEnvironment(
    'UPDATE_SIGNING_PUBLIC_KEY_B64',
    defaultValue: '',
  );

  static String get displayVersion => 'v$version';
}

/// Parsed semantic version supporting optional leading `v`, `+build`, and
/// `-prerelease` suffixes.
final class AppVersion implements Comparable<AppVersion> {
  const AppVersion({
    required this.major,
    required this.minor,
    required this.patch,
    this.build = 0,
    this.preRelease = '',
  });

  final int major;
  final int minor;
  final int patch;
  final int build;
  final String preRelease;

  static final RegExp _semverPattern = RegExp(
    r'^[vV]?(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?(?:\+(\d+))?$',
  );

  static AppVersion? tryParse(String raw, {int? fallbackBuild}) {
    final trimmed = raw.trim();
    final match = _semverPattern.firstMatch(trimmed);
    if (match == null) return null;

    final major = int.tryParse(match.group(1)!);
    final minor = int.tryParse(match.group(2)!);
    final patch = int.tryParse(match.group(3)!);
    if (major == null || minor == null || patch == null) return null;

    final pre = match.group(4) ?? '';
    final build = int.tryParse(match.group(5) ?? '') ?? fallbackBuild ?? 0;

    return AppVersion(
      major: major,
      minor: minor,
      patch: patch,
      build: build,
      preRelease: pre,
    );
  }

  bool isNewerThan(AppVersion other) => compareTo(other) > 0;

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);

    if (preRelease != other.preRelease) {
      if (preRelease.isEmpty) return 1;
      if (other.preRelease.isEmpty) return -1;
      return _comparePreRelease(preRelease, other.preRelease);
    }

    return build.compareTo(other.build);
  }

  static int _comparePreRelease(String a, String b) {
    final aParts = a.split('.');
    final bParts = b.split('.');
    final minLen = aParts.length < bParts.length ? aParts.length : bParts.length;
    for (var i = 0; i < minLen; i++) {
      final pa = aParts[i];
      final pb = bParts[i];
      if (pa == pb) continue;
      final na = int.tryParse(pa);
      final nb = int.tryParse(pb);
      if (na != null && nb != null) return na.compareTo(nb);
      if (na != null) return -1;
      if (nb != null) return 1;
      return pa.compareTo(pb);
    }
    return aParts.length.compareTo(bParts.length);
  }

  @override
  String toString() {
    final pre = preRelease.isEmpty ? '' : '-$preRelease';
    final bld = build > 0 ? '+$build' : '';
    return '$major.$minor.$patch$pre$bld';
  }
}
