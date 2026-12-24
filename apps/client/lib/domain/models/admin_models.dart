import 'package:freezed_annotation/freezed_annotation.dart';

import 'staff_user.dart';

part 'admin_models.freezed.dart';
part 'admin_models.g.dart';

enum AccountStatus { pendingActivation, active, suspended, deactivated }

enum AuditSeverity {
  info('info', 'Thông tin'),
  warning('warning', 'Cảnh báo'),
  critical('critical', 'Nghiêm trọng');

  const AuditSeverity(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AuditSeverity fromWire(String? raw) => switch (raw?.toLowerCase()) {
    'warning' => AuditSeverity.warning,
    'critical' => AuditSeverity.critical,
    _ => AuditSeverity.info,
  };
}

enum AuditOutcome {
  success('success', 'Thành công'),
  failure('failure', 'Thất bại'),
  denied('denied', 'Bị chặn');

  const AuditOutcome(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AuditOutcome fromWire(String? raw) => switch (raw?.toLowerCase()) {
    'failure' => AuditOutcome.failure,
    'denied' => AuditOutcome.denied,
    _ => AuditOutcome.success,
  };
}

enum AuditCategory {
  auth('auth', 'Xác thực'),
  admin('admin', 'Quản trị'),
  user('user', 'Người dùng'),
  chat('chat', 'Tin nhắn'),
  media('media', 'Tệp / Media'),
  call('call', 'Cuộc gọi'),
  security('security', 'Bảo mật'),
  system('system', 'Hệ thống');

  const AuditCategory(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static AuditCategory fromWire(String? raw) => switch (raw?.toLowerCase()) {
    'auth' => AuditCategory.auth,
    'admin' => AuditCategory.admin,
    'user' => AuditCategory.user,
    'chat' => AuditCategory.chat,
    'media' => AuditCategory.media,
    'call' => AuditCategory.call,
    'security' => AuditCategory.security,
    _ => AuditCategory.system,
  };

  static AuditCategory inferFromAction(String action) {
    final prefix = action.split('.').first;
    return fromWire(prefix);
  }
}

@freezed
abstract class HospitalPosition with _$HospitalPosition {
  const factory HospitalPosition({
    required String id,
    required String code,
    required String name,
    @Default('') String description,
    @Default(100) int level,
    @Default(false) bool isSystem,
    @Default(<AppPermission>[]) List<AppPermission> permissions,
    @Default(VisibilityScope.sameDepartment)
    VisibilityScope defaultVisibilityScope,
    @Default(<String>[]) List<String> defaultVisibleDepartmentIds,
    @Default(0) int userCount,
  }) = _HospitalPosition;

  factory HospitalPosition.fromJson(Map<String, dynamic> json) =>
      _$HospitalPositionFromJson(json);
}

@freezed
abstract class AdminStaffEntry with _$AdminStaffEntry {
  const factory AdminStaffEntry({
    required String id,
    required String employeeCode,
    required String fullName,
    required String title,
    required String departmentId,
    required String departmentName,
    required UserRole role,
    required AccountStatus status,
    @Default(0) int activeDevices,
    required DateTime updatedAt,
    String? positionId,
    @Default('') String positionName,
    VisibilityScope? visibilityScopeOverride,
    List<String>? visibleDepartmentIdsOverride,
    @Default(VisibilityScope.sameDepartment)
    VisibilityScope effectiveVisibilityScope,
    @Default(0) int avatarVersion,
    @Default(PresenceStatus.offline) PresenceStatus presence,
    @Default(104857600) int storageQuotaBytes,
    @Default(0) int storageUsedBytes,
  }) = _AdminStaffEntry;

  factory AdminStaffEntry.fromJson(Map<String, dynamic> json) =>
      _$AdminStaffEntryFromJson(json);
}

@freezed
abstract class ProvisionResult with _$ProvisionResult {
  const factory ProvisionResult({
    required String userId,
    required String employeeCode,
    required String activationCode,
    required DateTime expiresAt,
  }) = _ProvisionResult;

  factory ProvisionResult.fromJson(Map<String, dynamic> json) =>
      _$ProvisionResultFromJson(json);
}

@freezed
abstract class AuditLogEntry with _$AuditLogEntry {
  const factory AuditLogEntry({
    required String id,
    @Default(0) int seqNo,
    String? actorUserId,
    String? actorEmployeeCode,
    String? actorFullName,
    String? actorDeviceId,
    String? actorIp,
    String? userAgent,
    String? requestId,
    @Default(AuditCategory.system) AuditCategory category,
    @Default(AuditSeverity.info) AuditSeverity severity,
    @Default(AuditOutcome.success) AuditOutcome outcome,
    required String action,
    required String targetType,
    String? targetId,
    required String metadataJson,
    @Default('') String prevHash,
    @Default('') String entryHash,
    required DateTime createdAt,
  }) = _AuditLogEntry;

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) =>
      _$AuditLogEntryFromJson(json);
}

final class AuditLogSummary {
  const AuditLogSummary({
    this.total24h = 0,
    this.critical24h = 0,
    this.warning24h = 0,
    this.failure24h = 0,
  });

  final int total24h;
  final int critical24h;
  final int warning24h;
  final int failure24h;
}

final class AuditLogPage {
  const AuditLogPage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
    required this.hasMore,
    this.summary = const AuditLogSummary(),
  });

  final List<AuditLogEntry> items;
  final int total;
  final int limit;
  final int offset;
  final bool hasMore;
  final AuditLogSummary summary;
}

final class AuditChainVerifyResult {
  const AuditChainVerifyResult({
    required this.valid,
    required this.checkedCount,
    this.legacyCount = 0,
    this.firstBrokenSeq,
    this.firstBrokenId,
    this.latestSeq = 0,
    this.latestHash,
    required this.message,
  });

  final bool valid;
  final int checkedCount;
  final int legacyCount;
  final int? firstBrokenSeq;
  final String? firstBrokenId;
  final int latestSeq;
  final String? latestHash;
  final String message;
}

final class AuditLogFilter {
  const AuditLogFilter({
    this.query = '',
    this.category,
    this.severity,
    this.outcome,
    this.from,
    this.to,
  });

  final String query;
  final AuditCategory? category;
  final AuditSeverity? severity;
  final AuditOutcome? outcome;
  final DateTime? from;
  final DateTime? to;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      category != null ||
      severity != null ||
      outcome != null ||
      from != null ||
      to != null;

  AuditLogFilter copyWith({
    String? query,
    AuditCategory? category,
    bool clearCategory = false,
    AuditSeverity? severity,
    bool clearSeverity = false,
    AuditOutcome? outcome,
    bool clearOutcome = false,
    DateTime? from,
    bool clearFrom = false,
    DateTime? to,
    bool clearTo = false,
  }) {
    return AuditLogFilter(
      query: query ?? this.query,
      category: clearCategory ? null : (category ?? this.category),
      severity: clearSeverity ? null : (severity ?? this.severity),
      outcome: clearOutcome ? null : (outcome ?? this.outcome),
      from: clearFrom ? null : (from ?? this.from),
      to: clearTo ? null : (to ?? this.to),
    );
  }
}
