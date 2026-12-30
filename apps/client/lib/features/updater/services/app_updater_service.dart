import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../../../core/config/app_build_info.dart';
import '../../settings/providers/settings_providers.dart';
import '../models/app_release_info.dart';

class UpdateVerificationException implements Exception {
  const UpdateVerificationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class UpdateHttpException implements Exception {
  const UpdateHttpException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'HTTP $statusCode: $message';
}

typedef UpdateFetchTextFn = Future<({int statusCode, String body})> Function(
  Uri uri, {
  Map<String, String>? headers,
  Duration timeout,
});

typedef UpdateDownloadFileFn = Future<void> Function(
  Uri uri,
  File destination, {
  void Function(int received, int total)? onProgress,
  Duration timeout,
});

typedef UpdateLaunchProcessFn = Future<void> Function(
  String executable,
  List<String> arguments,
);

typedef UpdateVerifySignatureFn = bool Function({
  required String publicKeyB64,
  required List<int> message,
  required String signatureB64,
});

class AppUpdaterService {
  AppUpdaterService({
    UpdateFetchTextFn? fetchText,
    UpdateDownloadFileFn? downloadToFile,
    UpdateLaunchProcessFn? launchDetached,
    Uint8List? pinnedCaPem,
    String? releaseSigningPublicKeyB64,
    UpdateVerifySignatureFn? verifySignature,
  }) : _fetchText = fetchText ?? _buildDefaultFetchText(pinnedCaPem),
       _downloadToFile = downloadToFile ?? _buildDefaultDownloadToFile(pinnedCaPem),
       _launchDetached = launchDetached ?? _defaultLaunchDetached,
       _releaseSigningPublicKeyB64 =
           releaseSigningPublicKeyB64 ?? AppBuildInfo.releaseSigningPublicKeyB64,
       _verifySignature = verifySignature;

  final UpdateFetchTextFn _fetchText;
  final UpdateDownloadFileFn _downloadToFile;
  final UpdateLaunchProcessFn _launchDetached;
  final String _releaseSigningPublicKeyB64;
  final UpdateVerifySignatureFn? _verifySignature;

  static bool _isPublicGithubHost(String host) {
    final lower = host.toLowerCase();
    return lower == 'github.com' ||
        lower == 'api.github.com' ||
        lower.endsWith('.github.com') ||
        lower.endsWith('.githubusercontent.com');
  }

  static HttpClient _createHttpClient(
    Uint8List? pinnedCaPem,
    Duration timeout,
    Uri uri,
  ) {
    final SecurityContext? ctx;
    if (pinnedCaPem != null &&
        pinnedCaPem.isNotEmpty &&
        !_isPublicGithubHost(uri.host)) {
      ctx = SecurityContext(withTrustedRoots: false)
        ..setTrustedCertificatesBytes(pinnedCaPem);
    } else {
      ctx = null;
    }
    return HttpClient(context: ctx)..connectionTimeout = timeout;
  }

  static String _normalizeBaseUrl(String baseUrl) {
    final trimmed = baseUrl.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  static UpdateFetchTextFn _buildDefaultFetchText(Uint8List? pinnedCaPem) {
    return (
      Uri uri, {
      Map<String, String>? headers,
      Duration timeout = const Duration(seconds: 15),
    }) async {
      final client = _createHttpClient(pinnedCaPem, timeout, uri);
      try {
        final request = await client.getUrl(uri).timeout(timeout);
        request.followRedirects = true;
        request.headers.set(
          HttpHeaders.userAgentHeader,
          'BVDKKH-Message/${AppBuildInfo.version}',
        );
        headers?.forEach(request.headers.set);
        final response = await request.close().timeout(timeout);
        final body = await response.transform(utf8.decoder).join().timeout(timeout);
        return (statusCode: response.statusCode, body: body);
      } finally {
        client.close(force: true);
      }
    };
  }

  static UpdateDownloadFileFn _buildDefaultDownloadToFile(Uint8List? pinnedCaPem) {
    return (
      Uri uri,
      File destination, {
      void Function(int received, int total)? onProgress,
      Duration timeout = const Duration(seconds: 15),
    }) async {
      final client = _createHttpClient(pinnedCaPem, timeout, uri);
      try {
        final request = await client.getUrl(uri).timeout(timeout);
        request.followRedirects = true;
        request.headers.set(
          HttpHeaders.userAgentHeader,
          'BVDKKH-Message/${AppBuildInfo.version}',
        );
        final response = await request.close().timeout(timeout);
        if (response.statusCode >= 400) {
          throw UpdateHttpException(
            response.statusCode,
            'Không thể tải tệp cập nhật (${response.statusCode}).',
          );
        }
        final total = response.contentLength > 0 ? response.contentLength : 0;
        var received = 0;
        final sink = destination.openWrite();
        try {
          await for (final chunk in response) {
            sink.add(chunk);
            received += chunk.length;
            onProgress?.call(received, total);
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
      } finally {
        client.close(force: true);
      }
    };
  }

  static Future<void> _defaultLaunchDetached(
    String executable,
    List<String> arguments,
  ) async {
    await Process.start(
      executable,
      arguments,
      workingDirectory: Directory.systemTemp.path,
      mode: ProcessStartMode.detached,
    );
  }

  static String _resolvePowerShellExecutable() {
    final systemRoot = Platform.environment['SystemRoot'];
    if (systemRoot != null && systemRoot.isNotEmpty) {
      final full = p.join(
        systemRoot,
        'System32',
        'WindowsPowerShell',
        'v1.0',
        'powershell.exe',
      );
      if (File(full).existsSync()) {
        return full;
      }
    }
    return 'powershell.exe';
  }

  static String _resolveCmdExecutable() {
    final comSpec = Platform.environment['ComSpec'];
    if (comSpec != null && comSpec.isNotEmpty && File(comSpec).existsSync()) {
      return comSpec;
    }
    final systemRoot = Platform.environment['SystemRoot'];
    if (systemRoot != null && systemRoot.isNotEmpty) {
      final full = p.join(systemRoot, 'System32', 'cmd.exe');
      if (File(full).existsSync()) {
        return full;
      }
    }
    return 'cmd.exe';
  }

  /// Generates a minimal ASCII/UTF-8 (NO BOM) `.cmd` trampoline so Dart's
  /// `ProcessStartMode.detached` gives Windows PowerShell 5.1 a valid `NUL`
  /// stdin handle (direct detached `powershell.exe` exits silently on Windows).
  static String buildCmdLauncherScript({
    required String powerShellExe,
    required String ps1Path,
    String? consoleLogPath,
  }) {
    final resolvedConsoleLog =
        consoleLogPath ??
        p.join(Directory.systemTemp.path, 'bvdkkh_updater_console.log');
    return [
      '@echo off',
      'chcp 65001 > NUL 2>&1',
      '"$powerShellExe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "$ps1Path" < NUL >> "$resolvedConsoleLog" 2>&1',
      r'del /f /q "%~f0" > NUL 2>&1',
      '',
    ].join('\r\n');
  }

  Future<AppReleaseInfo?> _checkLan(String lanServerUrl, Duration timeout) async {
    final normalized = _normalizeBaseUrl(lanServerUrl);
    if (normalized.isEmpty) return null;
    final uri = Uri.tryParse('$normalized/api/v1/releases/latest');
    if (uri == null) return null;

    final res = await _fetchText(
      uri,
      headers: const {'Accept': 'application/json'},
      timeout: timeout,
    );
    if (res.statusCode == 404) return null;
    if (res.statusCode >= 400) {
      throw UpdateHttpException(
        res.statusCode,
        'Máy chủ LAN trả về lỗi ${res.statusCode} khi kiểm tra cập nhật.',
      );
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) return null;
    return AppReleaseInfo.fromManifestJson(
      decoded,
      source: UpdateSource.lan,
      baseUrl: normalized,
    );
  }

  Future<AppReleaseInfo?> _checkGithub(String githubRepo, Duration timeout) async {
    final repo = githubRepo.trim();
    if (repo.isEmpty || !repo.contains('/')) return null;

    final apiUri = Uri.parse('https://api.github.com/repos/$repo/releases/latest');
    final res = await _fetchText(
      apiUri,
      headers: const {'Accept': 'application/vnd.github+json'},
      timeout: timeout,
    );
    if (res.statusCode == 404) return null;
    if (res.statusCode >= 400) {
      throw UpdateHttpException(
        res.statusCode,
        'GitHub Releases trả về lỗi ${res.statusCode}.',
      );
    }

    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) return null;

    final assets = decoded['assets'] as List<dynamic>? ?? const <dynamic>[];
    String? latestJsonUrl;
    String? shaSumsUrl;
    for (final asset in assets) {
      if (asset is! Map<String, dynamic>) continue;
      final name = ((asset['name'] as String?) ?? '').trim().toLowerCase();
      final url = ((asset['browser_download_url'] as String?) ?? '').trim();
      if (url.isEmpty) continue;
      if (name == 'latest.json') {
        latestJsonUrl = url;
      } else if (name == 'sha256sums.txt') {
        shaSumsUrl = url;
      }
    }

    if (latestJsonUrl != null) {
      final manifestRes = await _fetchText(
        Uri.parse(latestJsonUrl),
        headers: const {'Accept': 'application/json'},
        timeout: timeout,
      );
      if (manifestRes.statusCode < 400) {
        final manifestJson = jsonDecode(manifestRes.body);
        if (manifestJson is Map<String, dynamic>) {
          final parsed = AppReleaseInfo.fromManifestJson(
            manifestJson,
            source: UpdateSource.github,
          );
          if (parsed != null && parsed.hasAnyArtifact) {
            return parsed;
          }
        }
      }
    }

    var shaMap = const <String, String>{};
    if (shaSumsUrl != null) {
      try {
        final shaRes = await _fetchText(
          Uri.parse(shaSumsUrl),
          timeout: timeout,
        );
        if (shaRes.statusCode < 400) {
          shaMap = AppReleaseInfo.parseSha256Sums(shaRes.body);
        }
      } catch (_) {}
    }

    return AppReleaseInfo.fromGithubReleaseJson(
      decoded,
      sha256ByFilename: shaMap,
    );
  }

  /// Checks the configured update source(s) and returns the release info ONLY
  /// when it is strictly newer than [currentVersion]+[currentBuildNumber].
  Future<AppReleaseInfo?> checkForUpdate({
    required UpdateSource source,
    required String lanServerUrl,
    required String githubRepo,
    required String currentVersion,
    required int currentBuildNumber,
  }) async {
    AppReleaseInfo? candidate;
    Object? lastError;

    switch (source) {
      case UpdateSource.lan:
        candidate = await _checkLan(lanServerUrl, const Duration(seconds: 10));
      case UpdateSource.github:
        if (githubRepo.trim().isEmpty) {
          throw const UpdateVerificationException(
            'Chưa cấu hình kho GitHub Releases (dạng owner/repo).',
          );
        }
        candidate = await _checkGithub(githubRepo, const Duration(seconds: 15));
      case UpdateSource.auto:
        try {
          candidate = await _checkLan(lanServerUrl, const Duration(seconds: 5));
        } catch (err) {
          lastError = err;
        }
        if (candidate == null && githubRepo.trim().isNotEmpty) {
          try {
            candidate = await _checkGithub(
              githubRepo,
              const Duration(seconds: 15),
            );
          } catch (err) {
            lastError ??= err;
          }
        }
        if (candidate == null && lastError != null) {
          throw lastError;
        }
    }

    if (candidate == null || !candidate.hasAnyArtifact) {
      return null;
    }

    final currentSemver = AppVersion.tryParse(
      currentVersion,
      fallbackBuild: currentBuildNumber,
    );
    final remoteSemver = AppVersion.tryParse(
      candidate.version,
      fallbackBuild: candidate.buildNumber,
    );

    if (currentSemver == null || remoteSemver == null) {
      return null;
    }

    if (!remoteSemver.isNewerThan(currentSemver)) {
      return null;
    }

    final pubKey = _releaseSigningPublicKeyB64.trim();
    if (pubKey.isNotEmpty) {
      final verifier = _verifySignature;
      if (candidate.signature.trim().isEmpty || verifier == null) {
        throw const UpdateVerificationException(
          'Bản cập nhật thiếu chữ ký số Ed25519 hợp lệ.',
        );
      }
      final payloadBytes = utf8.encode(candidate.canonicalSignaturePayload());
      final ok = verifier(
        publicKeyB64: pubKey,
        message: payloadBytes,
        signatureB64: candidate.signature.trim(),
      );
      if (!ok) {
        throw const UpdateVerificationException(
          'Chữ ký số Ed25519 của bản cập nhật không hợp lệ.',
        );
      }
    }

    return candidate;
  }

  WindowsInstallMode detectInstallMode({String? executablePath}) {
    final exePath = executablePath ?? Platform.resolvedExecutable;
    final dir = p.dirname(exePath);
    if (File(p.join(dir, 'unins000.exe')).existsSync()) {
      return WindowsInstallMode.innoSetup;
    }
    if (File(p.join(dir, 'msi_installed.flag')).existsSync()) {
      return WindowsInstallMode.msi;
    }
    return WindowsInstallMode.portableZip;
  }

  ReleaseArtifact? selectArtifact(
    AppReleaseInfo release,
    WindowsInstallMode mode,
  ) {
    return switch (mode) {
      WindowsInstallMode.innoSetup => release.exe ?? release.zip ?? release.msi,
      WindowsInstallMode.msi => release.msi ?? release.exe ?? release.zip,
      WindowsInstallMode.portableZip => release.zip ?? release.exe ?? release.msi,
    };
  }

  static Future<String> computeFileSha256(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString().toLowerCase();
  }

  Future<({File file, String sha256})> downloadAndVerify({
    required ReleaseArtifact artifact,
    required Directory targetDir,
    void Function(int received, int total)? onProgress,
  }) async {
    await targetDir.create(recursive: true);
    final safeName = p.basename(artifact.filename);
    final finalFile = File(p.join(targetDir.path, safeName));
    final expectedHash = artifact.sha256.trim().toLowerCase();

    if (expectedHash.isNotEmpty && await finalFile.exists()) {
      final cachedHash = await computeFileSha256(finalFile);
      if (cachedHash == expectedHash) {
        final size = await finalFile.length();
        onProgress?.call(size, size);
        return (file: finalFile, sha256: cachedHash);
      }
      await finalFile.delete();
    }

    final partFile = File(p.join(targetDir.path, '$safeName.part'));
    if (await partFile.exists()) {
      await partFile.delete();
    }

    await _downloadToFile(
      Uri.parse(artifact.url),
      partFile,
      onProgress: onProgress,
      timeout: const Duration(seconds: 20),
    );

    final actualHash = await computeFileSha256(partFile);
    if (expectedHash.isNotEmpty && actualHash != expectedHash) {
      if (await partFile.exists()) {
        await partFile.delete();
      }
      throw UpdateVerificationException(
        'Mã kiểm tra SHA-256 không khớp cho tệp $safeName (kỳ vọng ${expectedHash.substring(0, 8)}..., thực tế ${actualHash.substring(0, 8)}...).',
      );
    }

    if (await finalFile.exists()) {
      await finalFile.delete();
    }
    final savedFile = await partFile.rename(finalFile.path);
    return (file: savedFile, sha256: actualHash);
  }

  static String _psQuote(String s) => s.replaceAll("'", "''");

  static String _psCommonHelpers() => r'''
function Write-Log {
  param([string]$Message)
  $ts = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
  try {
    Add-Content -Path $LogPath -Value "[$ts] $Message" -Encoding UTF8 -ErrorAction SilentlyContinue
  } catch {}
}

function Stop-AppInstances {
  param([int]$TargetPid, [string]$TargetInstallDir)
  for ($i = 0; $i -lt 20; $i++) {
    if (-not (Get-Process -Id $TargetPid -ErrorAction SilentlyContinue)) { break }
    Start-Sleep -Milliseconds 500
  }
  $stillAlive = Get-Process -Id $TargetPid -ErrorAction SilentlyContinue
  if ($stillAlive) {
    Write-Log "Parent PID $TargetPid still running after 10s; forcing stop."
    Stop-Process -Id $TargetPid -Force -ErrorAction SilentlyContinue
  }
  $normDir = $TargetInstallDir.TrimEnd('\')
  Get-Process -Name 'BVDKKH-Message' -ErrorAction SilentlyContinue | ForEach-Object {
    $procPath = $null
    try { $procPath = $_.Path } catch {}
    if ($procPath -and $procPath.StartsWith($normDir, [System.StringComparison]::OrdinalIgnoreCase)) {
      Write-Log "Stopping lingering instance PID $($_.Id) at $procPath"
      Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
    }
  }
  Start-Sleep -Milliseconds 1000
}

function Start-UpdatedApp {
  param([string]$TargetExe, [string]$TargetInstallDir)
  if (-not (Test-Path $TargetExe)) {
    Write-Log "Executable not found for relaunch: $TargetExe"
    return
  }
  $normDir = $TargetInstallDir.TrimEnd('\')
  $alreadyRunning = Get-Process -Name 'BVDKKH-Message' -ErrorAction SilentlyContinue | Where-Object {
    $procPath = $null
    try { $procPath = $_.Path } catch {}
    $procPath -and $procPath.StartsWith($normDir, [System.StringComparison]::OrdinalIgnoreCase)
  }
  if ($alreadyRunning) {
    Write-Log "Updated app is already running; skipping duplicate launch."
    return
  }
  Write-Log "Relaunching $TargetExe --after-update"
  Start-Process -FilePath $TargetExe -ArgumentList '--after-update' -WorkingDirectory $TargetInstallDir | Out-Null
}
''';

  static String buildInnoUpdaterScript({
    required int parentPid,
    required String installerPath,
    required String installDir,
    required String executablePath,
    String? logPath,
    String? innoLogPath,
    bool cleanupInstallerPath = false,
  }) {
    final resolvedLog =
        logPath ?? p.join(Directory.systemTemp.path, 'bvdkkh_updater.log');
    final resolvedInnoLog =
        innoLogPath ??
        p.join(Directory.systemTemp.path, 'bvdkkh_inno_setup.log');
    return '''
\$ErrorActionPreference = 'Stop'
\$ParentPid = $parentPid
\$InstallerPath = '${_psQuote(installerPath)}'
\$InstallDir = '${_psQuote(installDir)}'
\$ExePath = '${_psQuote(executablePath)}'
\$LogPath = '${_psQuote(resolvedLog)}'
\$InnoLogPath = '${_psQuote(resolvedInnoLog)}'
\$CleanupInstaller = \$${cleanupInstallerPath ? 'true' : 'false'}

${_psCommonHelpers()}

try {
  Write-Log "=== Inno Setup update started (parent PID \$ParentPid) ==="
  Write-Log "Installer: \$InstallerPath"
  Write-Log "InstallDir: \$InstallDir"

  Stop-AppInstances -TargetPid \$ParentPid -TargetInstallDir \$InstallDir

  \$isWritable = \$false
  try {
    \$probe = Join-Path \$InstallDir ('.bvdkkh_upd_probe_' + [System.Guid]::NewGuid().ToString('N'))
    [System.IO.File]::WriteAllText(\$probe, 'ok')
    Remove-Item -Path \$probe -Force -ErrorAction SilentlyContinue
    \$isWritable = \$true
  } catch {
    \$isWritable = \$false
  }

  \$scopeArg = if (\$isWritable) { '/CURRENTUSER' } else { '/ALLUSERS' }
  \$innoArgString = "/SP- /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /NOCANCEL /CLOSEAPPLICATIONS /FORCECLOSEAPPLICATIONS /DIR=`"\$InstallDir`" /LOG=`"\$InnoLogPath`" \$scopeArg"
  Write-Log "Running Inno Setup (writable=\$isWritable, scope=\$scopeArg, args=\$innoArgString)"
  if (\$isWritable) {
    \$proc = Start-Process -FilePath \$InstallerPath -ArgumentList \$innoArgString -Wait -PassThru
  } else {
    \$proc = Start-Process -FilePath \$InstallerPath -ArgumentList \$innoArgString -Verb RunAs -Wait -PassThru
  }
  Write-Log "Inno Setup exit code: \$(\$proc.ExitCode)"
  Start-Sleep -Milliseconds 1200
  Start-UpdatedApp -TargetExe \$ExePath -TargetInstallDir \$InstallDir
} catch {
  Write-Log "ERROR during Inno update: \$(\$_.Exception.Message)"
  Start-UpdatedApp -TargetExe \$ExePath -TargetInstallDir \$InstallDir
} finally {
  if (\$CleanupInstaller -and (Test-Path \$InstallerPath)) {
    Remove-Item -Path \$InstallerPath -Force -ErrorAction SilentlyContinue
  }
  Remove-Item -Path \$MyInvocation.MyCommand.Path -Force -ErrorAction SilentlyContinue
}
''';
  }

  static String buildPortableUpdaterScript({
    required int parentPid,
    required String zipPath,
    required String installDir,
    required String executablePath,
    String? logPath,
    bool cleanupPackage = false,
  }) {
    final resolvedLog =
        logPath ?? p.join(Directory.systemTemp.path, 'bvdkkh_updater.log');
    return '''
\$ErrorActionPreference = 'Stop'
\$ParentPid = $parentPid
\$ZipPath = '${_psQuote(zipPath)}'
\$InstallDir = '${_psQuote(installDir)}'
\$ExePath = '${_psQuote(executablePath)}'
\$LogPath = '${_psQuote(resolvedLog)}'
\$CleanupPackage = \$${cleanupPackage ? 'true' : 'false'}
\$TempExtract = Join-Path ([System.IO.Path]::GetTempPath()) ('bvdkkh_update_' + [System.Guid]::NewGuid().ToString('N'))

${_psCommonHelpers()}

try {
  Write-Log "=== Portable ZIP update started (parent PID \$ParentPid) ==="
  Write-Log "ZipPath: \$ZipPath"
  Write-Log "InstallDir: \$InstallDir"

  Stop-AppInstances -TargetPid \$ParentPid -TargetInstallDir \$InstallDir

  if (Test-Path \$TempExtract) { Remove-Item -Recurse -Force \$TempExtract }
  Expand-Archive -Path \$ZipPath -DestinationPath \$TempExtract -Force

  Write-Log "Copying files via robocopy (preserving app_data)"
  & robocopy "\$TempExtract" "\$InstallDir" /E /XD app_data /R:15 /W:1 /NP | Out-Null
  \$rc = \$LASTEXITCODE
  Write-Log "robocopy exit code: \$rc"
  if (\$rc -ge 8) {
    throw "robocopy failed with exit code \$rc"
  }

  Start-UpdatedApp -TargetExe \$ExePath -TargetInstallDir \$InstallDir
} catch {
  Write-Log "ERROR during Portable ZIP update: \$(\$_.Exception.Message)"
  Start-UpdatedApp -TargetExe \$ExePath -TargetInstallDir \$InstallDir
} finally {
  if (Test-Path \$TempExtract) { Remove-Item -Recurse -Force \$TempExtract -ErrorAction SilentlyContinue }
  if (\$CleanupPackage -and (Test-Path \$ZipPath)) {
    Remove-Item -Path \$ZipPath -Force -ErrorAction SilentlyContinue
  }
  Remove-Item -Path \$MyInvocation.MyCommand.Path -Force -ErrorAction SilentlyContinue
}
''';
  }

  static String buildMsiUpdaterScript({
    required int parentPid,
    required String msiPath,
    required String executablePath,
    String? installDir,
    String? logPath,
    String? msiLogPath,
    bool cleanupPackage = false,
  }) {
    final resolvedInstallDir = installDir ?? p.dirname(executablePath);
    final resolvedLog =
        logPath ?? p.join(Directory.systemTemp.path, 'bvdkkh_updater.log');
    final resolvedMsiLog =
        msiLogPath ??
        p.join(Directory.systemTemp.path, 'bvdkkh_msi_setup.log');
    return '''
\$ErrorActionPreference = 'Stop'
\$ParentPid = $parentPid
\$MsiPath = '${_psQuote(msiPath)}'
\$InstallDir = '${_psQuote(resolvedInstallDir)}'
\$ExePath = '${_psQuote(executablePath)}'
\$LogPath = '${_psQuote(resolvedLog)}'
\$MsiLogPath = '${_psQuote(resolvedMsiLog)}'
\$CleanupPackage = \$${cleanupPackage ? 'true' : 'false'}

${_psCommonHelpers()}

try {
  Write-Log "=== MSI update started (parent PID \$ParentPid) ==="
  Write-Log "MsiPath: \$MsiPath"
  Write-Log "InstallDir: \$InstallDir"

  Stop-AppInstances -TargetPid \$ParentPid -TargetInstallDir \$InstallDir

  \$msiArgString = "/i `"\$MsiPath`" /passive /norestart /L*v `"\$MsiLogPath`""
  Write-Log "Running msiexec \$msiArgString"
  \$proc = Start-Process -FilePath 'msiexec.exe' -ArgumentList \$msiArgString -Verb RunAs -Wait -PassThru
  Write-Log "msiexec exit code: \$(\$proc.ExitCode)"
  if (\$proc.ExitCode -eq 0 -or \$proc.ExitCode -eq 3010) {
    Start-Sleep -Milliseconds 1000
    Start-UpdatedApp -TargetExe \$ExePath -TargetInstallDir \$InstallDir
  } else {
    Write-Log "MSI install returned non-success code \$(\$proc.ExitCode); relaunching existing app."
    Start-UpdatedApp -TargetExe \$ExePath -TargetInstallDir \$InstallDir
  }
} catch {
  Write-Log "ERROR during MSI update: \$(\$_.Exception.Message)"
  Start-UpdatedApp -TargetExe \$ExePath -TargetInstallDir \$InstallDir
} finally {
  if (\$CleanupPackage -and (Test-Path \$MsiPath)) {
    Remove-Item -Path \$MsiPath -Force -ErrorAction SilentlyContinue
  }
  Remove-Item -Path \$MyInvocation.MyCommand.Path -Force -ErrorAction SilentlyContinue
}
''';
  }

  static bool _isPathInside(String candidatePath, String dirPath) {
    final normCandidate = p.normalize(p.absolute(candidatePath)).toLowerCase();
    final normDir = p.normalize(p.absolute(dirPath)).toLowerCase();
    return normCandidate == normDir ||
        normCandidate.startsWith('$normDir${Platform.pathSeparator}');
  }

  Future<void> applyUpdateAndRestart({
    required File downloadedFile,
    required WindowsInstallMode installMode,
    required Future<void> Function() requestAppQuit,
    String? executablePath,
  }) async {
    if (!await downloadedFile.exists()) {
      throw const UpdateVerificationException(
        'Không tìm thấy tệp cập nhật đã tải xuống.',
      );
    }

    final exePath = executablePath ?? Platform.resolvedExecutable;
    final installDir = p.dirname(exePath);
    final ext = p.extension(downloadedFile.path).toLowerCase();
    final stamp = DateTime.now().millisecondsSinceEpoch;

    var stagedPackagePath = downloadedFile.path;
    var cleanupPackage = false;
    if (_isPathInside(downloadedFile.path, installDir)) {
      try {
        final stagedFile = File(
          p.join(Directory.systemTemp.path, 'bvdkkh_pkg_$stamp$ext'),
        );
        await downloadedFile.copy(stagedFile.path);
        stagedPackagePath = stagedFile.path;
        cleanupPackage = true;
      } catch (_) {
        // Fallback to original path if temp copy fails.
        stagedPackagePath = downloadedFile.path;
        cleanupPackage = false;
      }
    }

    final String script;
    final String scriptName;
    if (ext == '.exe' ||
        (installMode == WindowsInstallMode.innoSetup && ext == '.exe')) {
      script = buildInnoUpdaterScript(
        parentPid: pid,
        installerPath: stagedPackagePath,
        installDir: installDir,
        executablePath: exePath,
        cleanupInstallerPath: cleanupPackage,
      );
      scriptName = 'bvdkkh_apply_inno_$stamp.ps1';
    } else if (ext == '.msi') {
      script = buildMsiUpdaterScript(
        parentPid: pid,
        msiPath: stagedPackagePath,
        executablePath: exePath,
        installDir: installDir,
        cleanupPackage: cleanupPackage,
      );
      scriptName = 'bvdkkh_apply_msi_$stamp.ps1';
    } else {
      script = buildPortableUpdaterScript(
        parentPid: pid,
        zipPath: stagedPackagePath,
        installDir: installDir,
        executablePath: exePath,
        cleanupPackage: cleanupPackage,
      );
      scriptName = 'bvdkkh_apply_zip_$stamp.ps1';
    }

    final scriptFile = File(p.join(Directory.systemTemp.path, scriptName));
    await scriptFile.writeAsBytes(
      <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(script)],
      flush: true,
    );

    final cmdScript = buildCmdLauncherScript(
      powerShellExe: _resolvePowerShellExecutable(),
      ps1Path: scriptFile.path,
    );
    final cmdFile = File(
      p.join(Directory.systemTemp.path, 'bvdkkh_launch_$stamp.cmd'),
    );
    // Write .cmd strictly WITHOUT UTF-8 BOM so cmd.exe parses `@echo off` cleanly.
    await cmdFile.writeAsBytes(utf8.encode(cmdScript), flush: true);

    await _launchDetached(
      _resolveCmdExecutable(),
      ['/c', cmdFile.path],
    );

    await requestAppQuit();
  }
}
