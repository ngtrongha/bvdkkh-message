// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'staff_user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_StaffUser _$StaffUserFromJson(Map<String, dynamic> json) => _StaffUser(
  id: json['id'] as String,
  employeeCode: json['employeeCode'] as String,
  fullName: json['fullName'] as String,
  title: json['title'] as String,
  departmentId: json['departmentId'] as String,
  role: $enumDecode(_$UserRoleEnumMap, json['role']),
  presence:
      $enumDecodeNullable(_$PresenceStatusEnumMap, json['presence']) ??
      PresenceStatus.offline,
  positionId: json['positionId'] as String?,
  positionName: json['positionName'] as String? ?? '',
  avatarVersion: (json['avatarVersion'] as num?)?.toInt() ?? 0,
  permissions:
      (json['permissions'] as List<dynamic>?)
          ?.map((e) => $enumDecode(_$AppPermissionEnumMap, e))
          .toList() ??
      const <AppPermission>[],
  effectiveVisibilityScope:
      $enumDecodeNullable(
        _$VisibilityScopeEnumMap,
        json['effectiveVisibilityScope'],
      ) ??
      VisibilityScope.sameDepartment,
  visibleDepartmentIds:
      (json['visibleDepartmentIds'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
);

Map<String, dynamic> _$StaffUserToJson(_StaffUser instance) =>
    <String, dynamic>{
      'id': instance.id,
      'employeeCode': instance.employeeCode,
      'fullName': instance.fullName,
      'title': instance.title,
      'departmentId': instance.departmentId,
      'role': _$UserRoleEnumMap[instance.role]!,
      'presence': _$PresenceStatusEnumMap[instance.presence]!,
      'positionId': instance.positionId,
      'positionName': instance.positionName,
      'avatarVersion': instance.avatarVersion,
      'permissions': instance.permissions
          .map((e) => _$AppPermissionEnumMap[e]!)
          .toList(),
      'effectiveVisibilityScope':
          _$VisibilityScopeEnumMap[instance.effectiveVisibilityScope]!,
      'visibleDepartmentIds': instance.visibleDepartmentIds,
    };

const _$UserRoleEnumMap = {
  UserRole.admin: 'admin',
  UserRole.departmentHead: 'departmentHead',
  UserRole.doctor: 'doctor',
  UserRole.nurse: 'nurse',
  UserRole.staff: 'staff',
};

const _$PresenceStatusEnumMap = {
  PresenceStatus.online: 'online',
  PresenceStatus.onDuty: 'onDuty',
  PresenceStatus.busy: 'busy',
  PresenceStatus.offline: 'offline',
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
