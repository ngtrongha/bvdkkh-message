import 'package:freezed_annotation/freezed_annotation.dart';

import 'staff_user.dart';

part 'admin_models.freezed.dart';
part 'admin_models.g.dart';

enum AccountStatus { pendingActivation, active, suspended, deactivated }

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
    String? actorUserId,
    String? actorDeviceId,
    required String action,
    required String targetType,
    String? targetId,
    required String metadataJson,
    required DateTime createdAt,
  }) = _AuditLogEntry;

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) =>
      _$AuditLogEntryFromJson(json);
}
