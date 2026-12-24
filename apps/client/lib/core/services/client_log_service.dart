import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path/path.dart' as p;

import 'app_storage_paths.dart';

enum ClientLogLevel {
  debug('DEBUG'),
  info('INFO'),
  warn('WARN'),
  error('ERROR');

  const ClientLogLevel(this.label);
  final String label;
}

final class ClientLogEntry {
  const ClientLogEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
    this.requestId,
    this.error,
  });

  final DateTime timestamp;
  final ClientLogLevel level;
  final String tag;
  final String message;
  final String? requestId;
  final String? error;

  Map<String, dynamic> toJson() => {
    'ts': timestamp.toUtc().toIso8601String(),
    'level': level.label,
    'tag': tag,
    'msg': message,
    if (requestId != null && requestId!.isNotEmpty) 'request_id': requestId,
    if (error != null && error!.isNotEmpty) 'error': error,
  };

  String toJsonLine() => jsonEncode(toJson());
}

final class ClientLogStats {
  const ClientLogStats({
    required this.directoryPath,
    required this.fileCount,
    required this.totalBytes,
  });

  final String directoryPath;
  final int fileCount;
  final int totalBytes;

  String get formattedSize {
    if (totalBytes <= 0) return '0 B';
    if (totalBytes < 1024) return '$totalBytes B';
    if (totalBytes < 1024 * 1024) {
      return '${(totalBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(totalBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

/// Local rotating JSONL diagnostic logger for BVDKKH-Message desktop workstations.
///
/// Automatically redacts tokens, passwords, activation codes, and TOTP secrets.
/// Safe for 100% air-gapped LAN operation (zero external telemetry).
class ClientLogService {
  ClientLogService._();

  static final ClientLogService instance = ClientLogService._();

  static const String _filePrefix = 'client-';
  static const String _fileSuffix = '.jsonl';
  static const int _maxRingEntries = 200;

  static final RegExp _bearerRegex = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _jsonSecretRegex = RegExp(
    r'"(password|new_password|current_password|access_token|refresh_token|activation_code|totp_code|token)"\s*:\s*"[^"]*"',
    caseSensitive: false,
  );
  static final RegExp _kvSecretRegex = RegExp(
    r'(password|access_token|refresh_token|activation_code|totp_code)=([^\s&;,]+)',
    caseSensitive: false,
  );
  static final RegExp _dateFileRegex = RegExp(
    r'^client-(\d{4}-\d{2}-\d{2})(?:\.\d+)?\.jsonl$',
  );

  final Queue<ClientLogEntry> _ring = Queue<ClientLogEntry>();
  Directory? _logsDir;
  int _maxFileBytes = 5 * 1024 * 1024;
  int _retentionDays = 14;
  bool _diskEnabled = false;
  Future<void> _writeChain = Future<void>.value();

  /// Exposed for quick in-app inspection and tests.
  List<ClientLogEntry> get recentEntries => List.unmodifiable(_ring);

  String? get logsDirectoryPath => _logsDir?.path;

  static String redactSensitive(String input) {
    if (input.isEmpty) return input;
    var out = input.replaceAll(_bearerRegex, 'Bearer [REDACTED]');
    out = out.replaceAllMapped(
      _jsonSecretRegex,
      (m) => '"${m.group(1)}":"[REDACTED]"',
    );
    out = out.replaceAllMapped(
      _kvSecretRegex,
      (m) => '${m.group(1)}=[REDACTED]',
    );
    return out;
  }

  Future<void> init({
    Directory? overrideLogsDir,
    int maxFileBytes = 5 * 1024 * 1024,
    int retentionDays = 14,
  }) async {
    _maxFileBytes = maxFileBytes;
    _retentionDays = retentionDays;

    if (overrideLogsDir == null &&
        Platform.environment.containsKey('FLUTTER_TEST')) {
      _diskEnabled = false;
      _logsDir = null;
      return;
    }

    try {
      final dir = overrideLogsDir ?? await AppStoragePaths.logsDir();
      await dir.create(recursive: true);
      _logsDir = dir;
      _diskEnabled = true;
      await _pruneOldFiles(dir, DateTime.now().toUtc());
    } catch (err) {
      _diskEnabled = false;
      if (kDebugMode) {
        debugPrint('ClientLogService init failed: $err');
      }
    }
  }

  void debug(String tag, String message, {String? requestId}) {
    _record(ClientLogLevel.debug, tag, message, requestId: requestId);
  }

  void info(String tag, String message, {String? requestId}) {
    _record(ClientLogLevel.info, tag, message, requestId: requestId);
  }

  void warn(
    String tag,
    String message, {
    String? requestId,
    Object? error,
  }) {
    _record(
      ClientLogLevel.warn,
      tag,
      message,
      requestId: requestId,
      error: error,
    );
  }

  void error(
    String tag,
    String message, {
    String? requestId,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final detail = switch ((error, stackTrace)) {
      (null, null) => null,
      (final e?, null) => e.toString(),
      (null, final st?) => _trimStack(st),
      (final e?, final st?) => '$e\n${_trimStack(st)}',
    };
    _record(
      ClientLogLevel.error,
      tag,
      message,
      requestId: requestId,
      errorText: detail,
    );
  }

  String _trimStack(StackTrace st) {
    final lines = st.toString().split('\n');
    return lines.take(15).join('\n');
  }

  void _record(
    ClientLogLevel level,
    String tag,
    String message, {
    String? requestId,
    Object? error,
    String? errorText,
  }) {
    final safeMsg = redactSensitive(message);
    final safeErr = (errorText ?? error?.toString());
    final redactedErr = safeErr == null ? null : redactSensitive(safeErr);
    final entry = ClientLogEntry(
      timestamp: DateTime.now().toUtc(),
      level: level,
      tag: tag,
      message: safeMsg,
      requestId: requestId,
      error: redactedErr,
    );

    _ring.addLast(entry);
    while (_ring.length > _maxRingEntries) {
      _ring.removeFirst();
    }

    if (!_diskEnabled || _logsDir == null) return;
    final dir = _logsDir!;
    final line = '${entry.toJsonLine()}\n';
    _writeChain = _writeChain
        .then((_) => _appendLine(dir, entry.timestamp, line))
        .catchError((_) {});
  }

  Future<void> flush() => _writeChain;

  String _dateStamp(DateTime utc) {
    final y = utc.year.toString().padLeft(4, '0');
    final m = utc.month.toString().padLeft(2, '0');
    final d = utc.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  File _partFile(Directory dir, String dateStr, int part) {
    final name = part == 0
        ? '$_filePrefix$dateStr$_fileSuffix'
        : '$_filePrefix$dateStr.$part$_fileSuffix';
    return File(p.join(dir.path, name));
  }

  Future<void> _appendLine(Directory dir, DateTime utc, String line) async {
    final dateStr = _dateStamp(utc);
    final lineBytes = utf8.encode(line).length;
    var part = 0;
    File target = _partFile(dir, dateStr, part);

    while (await target.exists()) {
      final len = await target.length();
      if (_maxFileBytes > 0 && len > 0 && len + lineBytes > _maxFileBytes) {
        part++;
        target = _partFile(dir, dateStr, part);
      } else {
        break;
      }
    }

    await target.writeAsString(line, mode: FileMode.append, flush: false);
    if (part == 0 && await target.length() == lineBytes) {
      await _pruneOldFiles(dir, utc);
    }
  }

  Future<void> _pruneOldFiles(Directory dir, DateTime nowUtc) async {
    if (!await dir.exists()) return;
    final cutoff = nowUtc.subtract(Duration(days: _retentionDays));
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final match = _dateFileRegex.firstMatch(p.basename(entity.path));
      if (match == null) continue;
      final parsed = DateTime.tryParse('${match.group(1)}T23:59:59Z');
      if (parsed != null && parsed.isBefore(cutoff)) {
        try {
          await entity.delete();
        } catch (_) {}
      }
    }
  }

  Future<ClientLogStats> getStats() async {
    final dir = _logsDir ?? await AppStoragePaths.logsDir();
    var count = 0;
    var bytes = 0;
    if (await dir.exists()) {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File && p.basename(entity.path).endsWith(_fileSuffix)) {
          count++;
          try {
            bytes += await entity.length();
          } catch (_) {}
        }
      }
    }
    return ClientLogStats(
      directoryPath: dir.path,
      fileCount: count,
      totalBytes: bytes,
    );
  }

  Future<File> exportDiagnosticBundle(
    String targetPath, {
    Map<String, String> metadata = const <String, String>{},
  }) async {
    await flush();
    final out = File(targetPath);
    await out.parent.create(recursive: true);

    final buf = StringBuffer()
      ..writeln('# BVDKKH-Message Client Diagnostic Log')
      ..writeln('# Exported UTC: ${DateTime.now().toUtc().toIso8601String()}')
      ..writeln(
        '# Platform: ${Platform.operatingSystem} (${Platform.operatingSystemVersion})',
      );
    for (final entry in metadata.entries) {
      buf.writeln('# ${entry.key}: ${redactSensitive(entry.value)}');
    }
    buf.writeln('---');

    final dir = _logsDir;
    if (dir != null && await dir.exists()) {
      final files = <File>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File && p.basename(entity.path).endsWith(_fileSuffix)) {
          files.add(entity);
        }
      }
      files.sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
      final recent = files.length > 5 ? files.sublist(files.length - 5) : files;
      for (final file in recent) {
        buf.writeln('=== ${p.basename(file.path)} ===');
        try {
          final content = await file.readAsString();
          buf.writeln(redactSensitive(content).trimRight());
        } catch (err) {
          buf.writeln('<<unable to read file: $err>>');
        }
      }
    } else {
      for (final entry in _ring) {
        buf.writeln(entry.toJsonLine());
      }
    }

    await out.writeAsString(buf.toString(), flush: true);
    return out;
  }

  Future<int> clearLogs() async {
    await flush();
    _ring.clear();
    final dir = _logsDir;
    if (dir == null || !await dir.exists()) return 0;
    var removed = 0;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File && p.basename(entity.path).endsWith(_fileSuffix)) {
        try {
          await entity.delete();
          removed++;
        } catch (_) {}
      }
    }
    return removed;
  }
}

final clientLogServiceProvider = Provider<ClientLogService>(
  (_) => ClientLogService.instance,
);
