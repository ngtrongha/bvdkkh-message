import 'package:freezed_annotation/freezed_annotation.dart';

part 'department.freezed.dart';
part 'department.g.dart';

enum DepartmentUnitType { board, khoa, phong, trungTam, toTruc }

extension DepartmentUnitTypeX on DepartmentUnitType {
  String get wireValue => switch (this) {
    DepartmentUnitType.board => 'board',
    DepartmentUnitType.khoa => 'khoa',
    DepartmentUnitType.phong => 'phong',
    DepartmentUnitType.trungTam => 'trung_tam',
    DepartmentUnitType.toTruc => 'to_truc',
  };

  String get label => switch (this) {
    DepartmentUnitType.board => 'Ban Giám đốc',
    DepartmentUnitType.khoa => 'Khoa',
    DepartmentUnitType.phong => 'Phòng',
    DepartmentUnitType.trungTam => 'Trung tâm',
    DepartmentUnitType.toTruc => 'Tổ trực',
  };

  static DepartmentUnitType fromWire(String raw) => switch (raw) {
    'board' => DepartmentUnitType.board,
    'phong' => DepartmentUnitType.phong,
    'trung_tam' => DepartmentUnitType.trungTam,
    'to_truc' => DepartmentUnitType.toTruc,
    _ => DepartmentUnitType.khoa,
  };
}

@freezed
abstract class Department with _$Department {
  const factory Department({
    required String id,
    String? parentId,
    required String code,
    required String name,
    @Default(0) int sortOrder,
    @Default(DepartmentUnitType.khoa) DepartmentUnitType unitType,
    @Default('') String description,
    @Default(true) bool isActive,
    @Default(0) int staffCount,
  }) = _Department;

  factory Department.fromJson(Map<String, dynamic> json) =>
      _$DepartmentFromJson(json);
}
