// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'admin_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_HospitalPosition _$HospitalPositionFromJson(Map<String, dynamic> json) =>
    _HospitalPosition(
      id: json['id'] as String,
      code: json['code'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      level: (json['level'] as num?)?.toInt() ?? 100,
      isSystem: json['isSystem'] as bool? ?? false,
      permissions:
          (json['permissions'] as List<dynamic>?)
              ?.map((e) => $enumDecode(_$AppPermissionEnumMap, e))
              .toList() ??
          const <AppPermission>[],
      defaultVisibilityScope:
          $enumDecodeNullable(
            _$VisibilityScopeEnumMap,
            json['defaultVisibilityScope'],
          ) ??
          VisibilityScope.sameDepartment,
      defaultVisibleDepartmentIds:
          (json['defaultVisibleDepartmentIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      userCount: (json['userCount'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$HospitalPositionToJson(_HospitalPosition instance) =>
    <String, dynamic>{
      'id': instance.id,
      'code': instance.code,
      'name': instance.name,
      'description': instance.description,
      'level': instance.level,
      'isSystem': instance.isSystem,
      'permissions': instance.permissions
          .map((e) => _$AppPermissionEnumMap[e]!)
          .toList(),
      'defaultVisibilityScope':
          _$VisibilityScopeEnumMap[instance.defaultVisibilityScope]!,
      'defaultVisibleDepartmentIds': instance.defaultVisibleDepartmentIds,
      'userCount': instance.userCount,
    };

const _$AppPermissionEnumMap = {
  AppPermission.manageUsers: 'manageUsers',
  AppPermission.manageDepartments: 'manageDepartments',
  AppPermission.managePositions: 'managePositions',
  AppPermission.viewAuditLogs: 'viewAuditLogs',
  AppPermission.broadcastAllHospital: 'broadcastAllHospital',
  AppPermission.createDepartmentRoom: 'createDepartmentRoom',
  AppPermission.createGroupChat: 'createGroupChat',
  AppPermission.sendUrgentAlert: 'sendUrgentAlert',
  AppPermission.viewAllUsers: 'viewAllUsers',
};

const _$VisibilityScopeEnumMap = {
  VisibilityScope.allHospital: 'allHospital',
  VisibilityScope.departmentTree: 'departmentTree',
  VisibilityScope.sameDepartment: 'sameDepartment',
  VisibilityScope.selectedDepartments: 'selectedDepartments',
};

_AdminStaffEntry _$AdminStaffEntryFromJson(Map<String, dynamic> json) =>
    _AdminStaffEntry(
      id: json['id'] as String,
      employeeCode: json['employeeCode'] as String,
      fullName: json['fullName'] as String,
      title: json['title'] as String,
      departmentId: json['departmentId'] as String,
      departmentName: json['departmentName'] as String,
      role: $enumDecode(_$UserRoleEnumMap, json['role']),
      status: $enumDecode(_$AccountStatusEnumMap, json['status']),
      activeDevices: (json['activeDevices'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      positionId: json['positionId'] as String?,
      positionName: json['positionName'] as String? ?? '',
      visibilityScopeOverride: $enumDecodeNullable(
        _$VisibilityScopeEnumMap,
        json['visibilityScopeOverride'],
      ),
      visibleDepartmentIdsOverride:
          (json['visibleDepartmentIdsOverride'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList(),
      effectiveVisibilityScope:
          $enumDecodeNullable(
            _$VisibilityScopeEnumMap,
            json['effectiveVisibilityScope'],
          ) ??
          VisibilityScope.sameDepartment,
      avatarVersion: (json['avatarVersion'] as num?)?.toInt() ?? 0,
      presence:
          $enumDecodeNullable(_$PresenceStatusEnumMap, json['presence']) ??
          PresenceStatus.offline,
      storageQuotaBytes:
          (json['storageQuotaBytes'] as num?)?.toInt() ?? 104857600,
      storageUsedBytes: (json['storageUsedBytes'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$AdminStaffEntryToJson(_AdminStaffEntry instance) =>
    <String, dynamic>{
      'id': instance.id,
      'employeeCode': instance.employeeCode,
      'fullName': instance.fullName,
      'title': instance.title,
      'departmentId': instance.departmentId,
      'departmentName': instance.departmentName,
      'role': _$UserRoleEnumMap[instance.role]!,
      'status': _$AccountStatusEnumMap[instance.status]!,
      'activeDevices': instance.activeDevices,
      'updatedAt': instance.updatedAt.toIso8601String(),
      'positionId': instance.positionId,
      'positionName': instance.positionName,
      'visibilityScopeOverride':
          _$VisibilityScopeEnumMap[instance.visibilityScopeOverride],
      'visibleDepartmentIdsOverride': instance.visibleDepartmentIdsOverride,
      'effectiveVisibilityScope':
          _$VisibilityScopeEnumMap[instance.effectiveVisibilityScope]!,
      'avatarVersion': instance.avatarVersion,
      'presence': _$PresenceStatusEnumMap[instance.presence]!,
      'storageQuotaBytes': instance.storageQuotaBytes,
      'storageUsedBytes': instance.storageUsedBytes,
    };

const _$UserRoleEnumMap = {
  UserRole.admin: 'admin',
  UserRole.departmentHead: 'departmentHead',
  UserRole.doctor: 'doctor',
  UserRole.nurse: 'nurse',
  UserRole.staff: 'staff',
};

const _$AccountStatusEnumMap = {
  AccountStatus.pendingActivation: 'pendingActivation',
  AccountStatus.active: 'active',
  AccountStatus.suspended: 'suspended',
  AccountStatus.deactivated: 'deactivated',
};

const _$PresenceStatusEnumMap = {
  PresenceStatus.online: 'online',
  PresenceStatus.onDuty: 'onDuty',
  PresenceStatus.busy: 'busy',
  PresenceStatus.offline: 'offline',
};

_ProvisionResult _$ProvisionResultFromJson(Map<String, dynamic> json) =>
    _ProvisionResult(
      userId: json['userId'] as String,
      employeeCode: json['employeeCode'] as String,
      activationCode: json['activationCode'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String),
    );

Map<String, dynamic> _$ProvisionResultToJson(_ProvisionResult instance) =>
    <String, dynamic>{
      'userId': instance.userId,
      'employeeCode': instance.employeeCode,
      'activationCode': instance.activationCode,
      'expiresAt': instance.expiresAt.toIso8601String(),
    };

_AuditLogEntry _$AuditLogEntryFromJson(Map<String, dynamic> json) =>
    _AuditLogEntry(
      id: json['id'] as String,
      seqNo: (json['seqNo'] as num?)?.toInt() ?? 0,
      actorUserId: json['actorUserId'] as String?,
      actorEmployeeCode: json['actorEmployeeCode'] as String?,
      actorFullName: json['actorFullName'] as String?,
      actorDeviceId: json['actorDeviceId'] as String?,
      actorIp: json['actorIp'] as String?,
      userAgent: json['userAgent'] as String?,
      requestId: json['requestId'] as String?,
      category:
          $enumDecodeNullable(_$AuditCategoryEnumMap, json['category']) ??
          AuditCategory.system,
      severity:
          $enumDecodeNullable(_$AuditSeverityEnumMap, json['severity']) ??
          AuditSeverity.info,
      outcome:
          $enumDecodeNullable(_$AuditOutcomeEnumMap, json['outcome']) ??
          AuditOutcome.success,
      action: json['action'] as String,
      targetType: json['targetType'] as String,
      targetId: json['targetId'] as String?,
      metadataJson: json['metadataJson'] as String,
      prevHash: json['prevHash'] as String? ?? '',
      entryHash: json['entryHash'] as String? ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
    );

Map<String, dynamic> _$AuditLogEntryToJson(_AuditLogEntry instance) =>
    <String, dynamic>{
      'id': instance.id,
      'seqNo': instance.seqNo,
      'actorUserId': instance.actorUserId,
      'actorEmployeeCode': instance.actorEmployeeCode,
      'actorFullName': instance.actorFullName,
      'actorDeviceId': instance.actorDeviceId,
      'actorIp': instance.actorIp,
      'userAgent': instance.userAgent,
      'requestId': instance.requestId,
      'category': _$AuditCategoryEnumMap[instance.category]!,
      'severity': _$AuditSeverityEnumMap[instance.severity]!,
      'outcome': _$AuditOutcomeEnumMap[instance.outcome]!,
      'action': instance.action,
      'targetType': instance.targetType,
      'targetId': instance.targetId,
      'metadataJson': instance.metadataJson,
      'prevHash': instance.prevHash,
      'entryHash': instance.entryHash,
      'createdAt': instance.createdAt.toIso8601String(),
    };

const _$AuditCategoryEnumMap = {
  AuditCategory.auth: 'auth',
  AuditCategory.admin: 'admin',
  AuditCategory.user: 'user',
  AuditCategory.chat: 'chat',
  AuditCategory.media: 'media',
  AuditCategory.call: 'call',
  AuditCategory.security: 'security',
  AuditCategory.system: 'system',
};

const _$AuditSeverityEnumMap = {
  AuditSeverity.info: 'info',
  AuditSeverity.warning: 'warning',
  AuditSeverity.critical: 'critical',
};

const _$AuditOutcomeEnumMap = {
  AuditOutcome.success: 'success',
  AuditOutcome.failure: 'failure',
  AuditOutcome.denied: 'denied',
};
