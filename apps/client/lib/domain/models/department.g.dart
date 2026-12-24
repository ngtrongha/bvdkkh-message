// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'department.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Department _$DepartmentFromJson(Map<String, dynamic> json) => _Department(
  id: json['id'] as String,
  parentId: json['parentId'] as String?,
  code: json['code'] as String,
  name: json['name'] as String,
  sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
  unitType:
      $enumDecodeNullable(_$DepartmentUnitTypeEnumMap, json['unitType']) ??
      DepartmentUnitType.khoa,
  description: json['description'] as String? ?? '',
  isActive: json['isActive'] as bool? ?? true,
  staffCount: (json['staffCount'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$DepartmentToJson(_Department instance) =>
    <String, dynamic>{
      'id': instance.id,
      'parentId': instance.parentId,
      'code': instance.code,
      'name': instance.name,
      'sortOrder': instance.sortOrder,
      'unitType': _$DepartmentUnitTypeEnumMap[instance.unitType]!,
      'description': instance.description,
      'isActive': instance.isActive,
      'staffCount': instance.staffCount,
    };

const _$DepartmentUnitTypeEnumMap = {
  DepartmentUnitType.board: 'board',
  DepartmentUnitType.khoa: 'khoa',
  DepartmentUnitType.phong: 'phong',
  DepartmentUnitType.trungTam: 'trungTam',
  DepartmentUnitType.toTruc: 'toTruc',
};
