// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'admin_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$HospitalPosition {

 String get id; String get code; String get name; String get description; int get level; bool get isSystem; List<AppPermission> get permissions; VisibilityScope get defaultVisibilityScope; List<String> get defaultVisibleDepartmentIds; int get userCount;
/// Create a copy of HospitalPosition
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HospitalPositionCopyWith<HospitalPosition> get copyWith => _$HospitalPositionCopyWithImpl<HospitalPosition>(this as HospitalPosition, _$identity);

  /// Serializes this HospitalPosition to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HospitalPosition&&(identical(other.id, id) || other.id == id)&&(identical(other.code, code) || other.code == code)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&(identical(other.level, level) || other.level == level)&&(identical(other.isSystem, isSystem) || other.isSystem == isSystem)&&const DeepCollectionEquality().equals(other.permissions, permissions)&&(identical(other.defaultVisibilityScope, defaultVisibilityScope) || other.defaultVisibilityScope == defaultVisibilityScope)&&const DeepCollectionEquality().equals(other.defaultVisibleDepartmentIds, defaultVisibleDepartmentIds)&&(identical(other.userCount, userCount) || other.userCount == userCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,code,name,description,level,isSystem,const DeepCollectionEquality().hash(permissions),defaultVisibilityScope,const DeepCollectionEquality().hash(defaultVisibleDepartmentIds),userCount);

@override
String toString() {
  return 'HospitalPosition(id: $id, code: $code, name: $name, description: $description, level: $level, isSystem: $isSystem, permissions: $permissions, defaultVisibilityScope: $defaultVisibilityScope, defaultVisibleDepartmentIds: $defaultVisibleDepartmentIds, userCount: $userCount)';
}


}

/// @nodoc
abstract mixin class $HospitalPositionCopyWith<$Res>  {
  factory $HospitalPositionCopyWith(HospitalPosition value, $Res Function(HospitalPosition) _then) = _$HospitalPositionCopyWithImpl;
@useResult
$Res call({
 String id, String code, String name, String description, int level, bool isSystem, List<AppPermission> permissions, VisibilityScope defaultVisibilityScope, List<String> defaultVisibleDepartmentIds, int userCount
});




}
/// @nodoc
class _$HospitalPositionCopyWithImpl<$Res>
    implements $HospitalPositionCopyWith<$Res> {
  _$HospitalPositionCopyWithImpl(this._self, this._then);

  final HospitalPosition _self;
  final $Res Function(HospitalPosition) _then;

/// Create a copy of HospitalPosition
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? code = null,Object? name = null,Object? description = null,Object? level = null,Object? isSystem = null,Object? permissions = null,Object? defaultVisibilityScope = null,Object? defaultVisibleDepartmentIds = null,Object? userCount = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as int,isSystem: null == isSystem ? _self.isSystem : isSystem // ignore: cast_nullable_to_non_nullable
as bool,permissions: null == permissions ? _self.permissions : permissions // ignore: cast_nullable_to_non_nullable
as List<AppPermission>,defaultVisibilityScope: null == defaultVisibilityScope ? _self.defaultVisibilityScope : defaultVisibilityScope // ignore: cast_nullable_to_non_nullable
as VisibilityScope,defaultVisibleDepartmentIds: null == defaultVisibleDepartmentIds ? _self.defaultVisibleDepartmentIds : defaultVisibleDepartmentIds // ignore: cast_nullable_to_non_nullable
as List<String>,userCount: null == userCount ? _self.userCount : userCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [HospitalPosition].
extension HospitalPositionPatterns on HospitalPosition {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HospitalPosition value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HospitalPosition() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HospitalPosition value)  $default,){
final _that = this;
switch (_that) {
case _HospitalPosition():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HospitalPosition value)?  $default,){
final _that = this;
switch (_that) {
case _HospitalPosition() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String code,  String name,  String description,  int level,  bool isSystem,  List<AppPermission> permissions,  VisibilityScope defaultVisibilityScope,  List<String> defaultVisibleDepartmentIds,  int userCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HospitalPosition() when $default != null:
return $default(_that.id,_that.code,_that.name,_that.description,_that.level,_that.isSystem,_that.permissions,_that.defaultVisibilityScope,_that.defaultVisibleDepartmentIds,_that.userCount);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String code,  String name,  String description,  int level,  bool isSystem,  List<AppPermission> permissions,  VisibilityScope defaultVisibilityScope,  List<String> defaultVisibleDepartmentIds,  int userCount)  $default,) {final _that = this;
switch (_that) {
case _HospitalPosition():
return $default(_that.id,_that.code,_that.name,_that.description,_that.level,_that.isSystem,_that.permissions,_that.defaultVisibilityScope,_that.defaultVisibleDepartmentIds,_that.userCount);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String code,  String name,  String description,  int level,  bool isSystem,  List<AppPermission> permissions,  VisibilityScope defaultVisibilityScope,  List<String> defaultVisibleDepartmentIds,  int userCount)?  $default,) {final _that = this;
switch (_that) {
case _HospitalPosition() when $default != null:
return $default(_that.id,_that.code,_that.name,_that.description,_that.level,_that.isSystem,_that.permissions,_that.defaultVisibilityScope,_that.defaultVisibleDepartmentIds,_that.userCount);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _HospitalPosition implements HospitalPosition {
  const _HospitalPosition({required this.id, required this.code, required this.name, this.description = '', this.level = 100, this.isSystem = false, final  List<AppPermission> permissions = const <AppPermission>[], this.defaultVisibilityScope = VisibilityScope.sameDepartment, final  List<String> defaultVisibleDepartmentIds = const <String>[], this.userCount = 0}): _permissions = permissions,_defaultVisibleDepartmentIds = defaultVisibleDepartmentIds;
  factory _HospitalPosition.fromJson(Map<String, dynamic> json) => _$HospitalPositionFromJson(json);

@override final  String id;
@override final  String code;
@override final  String name;
@override@JsonKey() final  String description;
@override@JsonKey() final  int level;
@override@JsonKey() final  bool isSystem;
 final  List<AppPermission> _permissions;
@override@JsonKey() List<AppPermission> get permissions {
  if (_permissions is EqualUnmodifiableListView) return _permissions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_permissions);
}

@override@JsonKey() final  VisibilityScope defaultVisibilityScope;
 final  List<String> _defaultVisibleDepartmentIds;
@override@JsonKey() List<String> get defaultVisibleDepartmentIds {
  if (_defaultVisibleDepartmentIds is EqualUnmodifiableListView) return _defaultVisibleDepartmentIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_defaultVisibleDepartmentIds);
}

@override@JsonKey() final  int userCount;

/// Create a copy of HospitalPosition
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HospitalPositionCopyWith<_HospitalPosition> get copyWith => __$HospitalPositionCopyWithImpl<_HospitalPosition>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$HospitalPositionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _HospitalPosition&&(identical(other.id, id) || other.id == id)&&(identical(other.code, code) || other.code == code)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&(identical(other.level, level) || other.level == level)&&(identical(other.isSystem, isSystem) || other.isSystem == isSystem)&&const DeepCollectionEquality().equals(other._permissions, _permissions)&&(identical(other.defaultVisibilityScope, defaultVisibilityScope) || other.defaultVisibilityScope == defaultVisibilityScope)&&const DeepCollectionEquality().equals(other._defaultVisibleDepartmentIds, _defaultVisibleDepartmentIds)&&(identical(other.userCount, userCount) || other.userCount == userCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,code,name,description,level,isSystem,const DeepCollectionEquality().hash(_permissions),defaultVisibilityScope,const DeepCollectionEquality().hash(_defaultVisibleDepartmentIds),userCount);

@override
String toString() {
  return 'HospitalPosition(id: $id, code: $code, name: $name, description: $description, level: $level, isSystem: $isSystem, permissions: $permissions, defaultVisibilityScope: $defaultVisibilityScope, defaultVisibleDepartmentIds: $defaultVisibleDepartmentIds, userCount: $userCount)';
}


}

/// @nodoc
abstract mixin class _$HospitalPositionCopyWith<$Res> implements $HospitalPositionCopyWith<$Res> {
  factory _$HospitalPositionCopyWith(_HospitalPosition value, $Res Function(_HospitalPosition) _then) = __$HospitalPositionCopyWithImpl;
@override @useResult
$Res call({
 String id, String code, String name, String description, int level, bool isSystem, List<AppPermission> permissions, VisibilityScope defaultVisibilityScope, List<String> defaultVisibleDepartmentIds, int userCount
});




}
/// @nodoc
class __$HospitalPositionCopyWithImpl<$Res>
    implements _$HospitalPositionCopyWith<$Res> {
  __$HospitalPositionCopyWithImpl(this._self, this._then);

  final _HospitalPosition _self;
  final $Res Function(_HospitalPosition) _then;

/// Create a copy of HospitalPosition
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? code = null,Object? name = null,Object? description = null,Object? level = null,Object? isSystem = null,Object? permissions = null,Object? defaultVisibilityScope = null,Object? defaultVisibleDepartmentIds = null,Object? userCount = null,}) {
  return _then(_HospitalPosition(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as int,isSystem: null == isSystem ? _self.isSystem : isSystem // ignore: cast_nullable_to_non_nullable
as bool,permissions: null == permissions ? _self._permissions : permissions // ignore: cast_nullable_to_non_nullable
as List<AppPermission>,defaultVisibilityScope: null == defaultVisibilityScope ? _self.defaultVisibilityScope : defaultVisibilityScope // ignore: cast_nullable_to_non_nullable
as VisibilityScope,defaultVisibleDepartmentIds: null == defaultVisibleDepartmentIds ? _self._defaultVisibleDepartmentIds : defaultVisibleDepartmentIds // ignore: cast_nullable_to_non_nullable
as List<String>,userCount: null == userCount ? _self.userCount : userCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$AdminStaffEntry {

 String get id; String get employeeCode; String get fullName; String get title; String get departmentId; String get departmentName; UserRole get role; AccountStatus get status; int get activeDevices; DateTime get updatedAt; String? get positionId; String get positionName; VisibilityScope? get visibilityScopeOverride; List<String>? get visibleDepartmentIdsOverride; VisibilityScope get effectiveVisibilityScope; int get avatarVersion; PresenceStatus get presence; int get storageQuotaBytes; int get storageUsedBytes;
/// Create a copy of AdminStaffEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminStaffEntryCopyWith<AdminStaffEntry> get copyWith => _$AdminStaffEntryCopyWithImpl<AdminStaffEntry>(this as AdminStaffEntry, _$identity);

  /// Serializes this AdminStaffEntry to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminStaffEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.employeeCode, employeeCode) || other.employeeCode == employeeCode)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.title, title) || other.title == title)&&(identical(other.departmentId, departmentId) || other.departmentId == departmentId)&&(identical(other.departmentName, departmentName) || other.departmentName == departmentName)&&(identical(other.role, role) || other.role == role)&&(identical(other.status, status) || other.status == status)&&(identical(other.activeDevices, activeDevices) || other.activeDevices == activeDevices)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.positionId, positionId) || other.positionId == positionId)&&(identical(other.positionName, positionName) || other.positionName == positionName)&&(identical(other.visibilityScopeOverride, visibilityScopeOverride) || other.visibilityScopeOverride == visibilityScopeOverride)&&const DeepCollectionEquality().equals(other.visibleDepartmentIdsOverride, visibleDepartmentIdsOverride)&&(identical(other.effectiveVisibilityScope, effectiveVisibilityScope) || other.effectiveVisibilityScope == effectiveVisibilityScope)&&(identical(other.avatarVersion, avatarVersion) || other.avatarVersion == avatarVersion)&&(identical(other.presence, presence) || other.presence == presence)&&(identical(other.storageQuotaBytes, storageQuotaBytes) || other.storageQuotaBytes == storageQuotaBytes)&&(identical(other.storageUsedBytes, storageUsedBytes) || other.storageUsedBytes == storageUsedBytes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,employeeCode,fullName,title,departmentId,departmentName,role,status,activeDevices,updatedAt,positionId,positionName,visibilityScopeOverride,const DeepCollectionEquality().hash(visibleDepartmentIdsOverride),effectiveVisibilityScope,avatarVersion,presence,storageQuotaBytes,storageUsedBytes]);

@override
String toString() {
  return 'AdminStaffEntry(id: $id, employeeCode: $employeeCode, fullName: $fullName, title: $title, departmentId: $departmentId, departmentName: $departmentName, role: $role, status: $status, activeDevices: $activeDevices, updatedAt: $updatedAt, positionId: $positionId, positionName: $positionName, visibilityScopeOverride: $visibilityScopeOverride, visibleDepartmentIdsOverride: $visibleDepartmentIdsOverride, effectiveVisibilityScope: $effectiveVisibilityScope, avatarVersion: $avatarVersion, presence: $presence, storageQuotaBytes: $storageQuotaBytes, storageUsedBytes: $storageUsedBytes)';
}


}

/// @nodoc
abstract mixin class $AdminStaffEntryCopyWith<$Res>  {
  factory $AdminStaffEntryCopyWith(AdminStaffEntry value, $Res Function(AdminStaffEntry) _then) = _$AdminStaffEntryCopyWithImpl;
@useResult
$Res call({
 String id, String employeeCode, String fullName, String title, String departmentId, String departmentName, UserRole role, AccountStatus status, int activeDevices, DateTime updatedAt, String? positionId, String positionName, VisibilityScope? visibilityScopeOverride, List<String>? visibleDepartmentIdsOverride, VisibilityScope effectiveVisibilityScope, int avatarVersion, PresenceStatus presence, int storageQuotaBytes, int storageUsedBytes
});




}
/// @nodoc
class _$AdminStaffEntryCopyWithImpl<$Res>
    implements $AdminStaffEntryCopyWith<$Res> {
  _$AdminStaffEntryCopyWithImpl(this._self, this._then);

  final AdminStaffEntry _self;
  final $Res Function(AdminStaffEntry) _then;

/// Create a copy of AdminStaffEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? employeeCode = null,Object? fullName = null,Object? title = null,Object? departmentId = null,Object? departmentName = null,Object? role = null,Object? status = null,Object? activeDevices = null,Object? updatedAt = null,Object? positionId = freezed,Object? positionName = null,Object? visibilityScopeOverride = freezed,Object? visibleDepartmentIdsOverride = freezed,Object? effectiveVisibilityScope = null,Object? avatarVersion = null,Object? presence = null,Object? storageQuotaBytes = null,Object? storageUsedBytes = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,employeeCode: null == employeeCode ? _self.employeeCode : employeeCode // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,departmentId: null == departmentId ? _self.departmentId : departmentId // ignore: cast_nullable_to_non_nullable
as String,departmentName: null == departmentName ? _self.departmentName : departmentName // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as UserRole,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as AccountStatus,activeDevices: null == activeDevices ? _self.activeDevices : activeDevices // ignore: cast_nullable_to_non_nullable
as int,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,positionId: freezed == positionId ? _self.positionId : positionId // ignore: cast_nullable_to_non_nullable
as String?,positionName: null == positionName ? _self.positionName : positionName // ignore: cast_nullable_to_non_nullable
as String,visibilityScopeOverride: freezed == visibilityScopeOverride ? _self.visibilityScopeOverride : visibilityScopeOverride // ignore: cast_nullable_to_non_nullable
as VisibilityScope?,visibleDepartmentIdsOverride: freezed == visibleDepartmentIdsOverride ? _self.visibleDepartmentIdsOverride : visibleDepartmentIdsOverride // ignore: cast_nullable_to_non_nullable
as List<String>?,effectiveVisibilityScope: null == effectiveVisibilityScope ? _self.effectiveVisibilityScope : effectiveVisibilityScope // ignore: cast_nullable_to_non_nullable
as VisibilityScope,avatarVersion: null == avatarVersion ? _self.avatarVersion : avatarVersion // ignore: cast_nullable_to_non_nullable
as int,presence: null == presence ? _self.presence : presence // ignore: cast_nullable_to_non_nullable
as PresenceStatus,storageQuotaBytes: null == storageQuotaBytes ? _self.storageQuotaBytes : storageQuotaBytes // ignore: cast_nullable_to_non_nullable
as int,storageUsedBytes: null == storageUsedBytes ? _self.storageUsedBytes : storageUsedBytes // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminStaffEntry].
extension AdminStaffEntryPatterns on AdminStaffEntry {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminStaffEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminStaffEntry() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminStaffEntry value)  $default,){
final _that = this;
switch (_that) {
case _AdminStaffEntry():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminStaffEntry value)?  $default,){
final _that = this;
switch (_that) {
case _AdminStaffEntry() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String employeeCode,  String fullName,  String title,  String departmentId,  String departmentName,  UserRole role,  AccountStatus status,  int activeDevices,  DateTime updatedAt,  String? positionId,  String positionName,  VisibilityScope? visibilityScopeOverride,  List<String>? visibleDepartmentIdsOverride,  VisibilityScope effectiveVisibilityScope,  int avatarVersion,  PresenceStatus presence,  int storageQuotaBytes,  int storageUsedBytes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminStaffEntry() when $default != null:
return $default(_that.id,_that.employeeCode,_that.fullName,_that.title,_that.departmentId,_that.departmentName,_that.role,_that.status,_that.activeDevices,_that.updatedAt,_that.positionId,_that.positionName,_that.visibilityScopeOverride,_that.visibleDepartmentIdsOverride,_that.effectiveVisibilityScope,_that.avatarVersion,_that.presence,_that.storageQuotaBytes,_that.storageUsedBytes);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String employeeCode,  String fullName,  String title,  String departmentId,  String departmentName,  UserRole role,  AccountStatus status,  int activeDevices,  DateTime updatedAt,  String? positionId,  String positionName,  VisibilityScope? visibilityScopeOverride,  List<String>? visibleDepartmentIdsOverride,  VisibilityScope effectiveVisibilityScope,  int avatarVersion,  PresenceStatus presence,  int storageQuotaBytes,  int storageUsedBytes)  $default,) {final _that = this;
switch (_that) {
case _AdminStaffEntry():
return $default(_that.id,_that.employeeCode,_that.fullName,_that.title,_that.departmentId,_that.departmentName,_that.role,_that.status,_that.activeDevices,_that.updatedAt,_that.positionId,_that.positionName,_that.visibilityScopeOverride,_that.visibleDepartmentIdsOverride,_that.effectiveVisibilityScope,_that.avatarVersion,_that.presence,_that.storageQuotaBytes,_that.storageUsedBytes);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String employeeCode,  String fullName,  String title,  String departmentId,  String departmentName,  UserRole role,  AccountStatus status,  int activeDevices,  DateTime updatedAt,  String? positionId,  String positionName,  VisibilityScope? visibilityScopeOverride,  List<String>? visibleDepartmentIdsOverride,  VisibilityScope effectiveVisibilityScope,  int avatarVersion,  PresenceStatus presence,  int storageQuotaBytes,  int storageUsedBytes)?  $default,) {final _that = this;
switch (_that) {
case _AdminStaffEntry() when $default != null:
return $default(_that.id,_that.employeeCode,_that.fullName,_that.title,_that.departmentId,_that.departmentName,_that.role,_that.status,_that.activeDevices,_that.updatedAt,_that.positionId,_that.positionName,_that.visibilityScopeOverride,_that.visibleDepartmentIdsOverride,_that.effectiveVisibilityScope,_that.avatarVersion,_that.presence,_that.storageQuotaBytes,_that.storageUsedBytes);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AdminStaffEntry implements AdminStaffEntry {
  const _AdminStaffEntry({required this.id, required this.employeeCode, required this.fullName, required this.title, required this.departmentId, required this.departmentName, required this.role, required this.status, this.activeDevices = 0, required this.updatedAt, this.positionId, this.positionName = '', this.visibilityScopeOverride, final  List<String>? visibleDepartmentIdsOverride, this.effectiveVisibilityScope = VisibilityScope.sameDepartment, this.avatarVersion = 0, this.presence = PresenceStatus.offline, this.storageQuotaBytes = 104857600, this.storageUsedBytes = 0}): _visibleDepartmentIdsOverride = visibleDepartmentIdsOverride;
  factory _AdminStaffEntry.fromJson(Map<String, dynamic> json) => _$AdminStaffEntryFromJson(json);

@override final  String id;
@override final  String employeeCode;
@override final  String fullName;
@override final  String title;
@override final  String departmentId;
@override final  String departmentName;
@override final  UserRole role;
@override final  AccountStatus status;
@override@JsonKey() final  int activeDevices;
@override final  DateTime updatedAt;
@override final  String? positionId;
@override@JsonKey() final  String positionName;
@override final  VisibilityScope? visibilityScopeOverride;
 final  List<String>? _visibleDepartmentIdsOverride;
@override List<String>? get visibleDepartmentIdsOverride {
  final value = _visibleDepartmentIdsOverride;
  if (value == null) return null;
  if (_visibleDepartmentIdsOverride is EqualUnmodifiableListView) return _visibleDepartmentIdsOverride;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override@JsonKey() final  VisibilityScope effectiveVisibilityScope;
@override@JsonKey() final  int avatarVersion;
@override@JsonKey() final  PresenceStatus presence;
@override@JsonKey() final  int storageQuotaBytes;
@override@JsonKey() final  int storageUsedBytes;

/// Create a copy of AdminStaffEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminStaffEntryCopyWith<_AdminStaffEntry> get copyWith => __$AdminStaffEntryCopyWithImpl<_AdminStaffEntry>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AdminStaffEntryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminStaffEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.employeeCode, employeeCode) || other.employeeCode == employeeCode)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.title, title) || other.title == title)&&(identical(other.departmentId, departmentId) || other.departmentId == departmentId)&&(identical(other.departmentName, departmentName) || other.departmentName == departmentName)&&(identical(other.role, role) || other.role == role)&&(identical(other.status, status) || other.status == status)&&(identical(other.activeDevices, activeDevices) || other.activeDevices == activeDevices)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.positionId, positionId) || other.positionId == positionId)&&(identical(other.positionName, positionName) || other.positionName == positionName)&&(identical(other.visibilityScopeOverride, visibilityScopeOverride) || other.visibilityScopeOverride == visibilityScopeOverride)&&const DeepCollectionEquality().equals(other._visibleDepartmentIdsOverride, _visibleDepartmentIdsOverride)&&(identical(other.effectiveVisibilityScope, effectiveVisibilityScope) || other.effectiveVisibilityScope == effectiveVisibilityScope)&&(identical(other.avatarVersion, avatarVersion) || other.avatarVersion == avatarVersion)&&(identical(other.presence, presence) || other.presence == presence)&&(identical(other.storageQuotaBytes, storageQuotaBytes) || other.storageQuotaBytes == storageQuotaBytes)&&(identical(other.storageUsedBytes, storageUsedBytes) || other.storageUsedBytes == storageUsedBytes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,employeeCode,fullName,title,departmentId,departmentName,role,status,activeDevices,updatedAt,positionId,positionName,visibilityScopeOverride,const DeepCollectionEquality().hash(_visibleDepartmentIdsOverride),effectiveVisibilityScope,avatarVersion,presence,storageQuotaBytes,storageUsedBytes]);

@override
String toString() {
  return 'AdminStaffEntry(id: $id, employeeCode: $employeeCode, fullName: $fullName, title: $title, departmentId: $departmentId, departmentName: $departmentName, role: $role, status: $status, activeDevices: $activeDevices, updatedAt: $updatedAt, positionId: $positionId, positionName: $positionName, visibilityScopeOverride: $visibilityScopeOverride, visibleDepartmentIdsOverride: $visibleDepartmentIdsOverride, effectiveVisibilityScope: $effectiveVisibilityScope, avatarVersion: $avatarVersion, presence: $presence, storageQuotaBytes: $storageQuotaBytes, storageUsedBytes: $storageUsedBytes)';
}


}

/// @nodoc
abstract mixin class _$AdminStaffEntryCopyWith<$Res> implements $AdminStaffEntryCopyWith<$Res> {
  factory _$AdminStaffEntryCopyWith(_AdminStaffEntry value, $Res Function(_AdminStaffEntry) _then) = __$AdminStaffEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, String employeeCode, String fullName, String title, String departmentId, String departmentName, UserRole role, AccountStatus status, int activeDevices, DateTime updatedAt, String? positionId, String positionName, VisibilityScope? visibilityScopeOverride, List<String>? visibleDepartmentIdsOverride, VisibilityScope effectiveVisibilityScope, int avatarVersion, PresenceStatus presence, int storageQuotaBytes, int storageUsedBytes
});




}
/// @nodoc
class __$AdminStaffEntryCopyWithImpl<$Res>
    implements _$AdminStaffEntryCopyWith<$Res> {
  __$AdminStaffEntryCopyWithImpl(this._self, this._then);

  final _AdminStaffEntry _self;
  final $Res Function(_AdminStaffEntry) _then;

/// Create a copy of AdminStaffEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? employeeCode = null,Object? fullName = null,Object? title = null,Object? departmentId = null,Object? departmentName = null,Object? role = null,Object? status = null,Object? activeDevices = null,Object? updatedAt = null,Object? positionId = freezed,Object? positionName = null,Object? visibilityScopeOverride = freezed,Object? visibleDepartmentIdsOverride = freezed,Object? effectiveVisibilityScope = null,Object? avatarVersion = null,Object? presence = null,Object? storageQuotaBytes = null,Object? storageUsedBytes = null,}) {
  return _then(_AdminStaffEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,employeeCode: null == employeeCode ? _self.employeeCode : employeeCode // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,departmentId: null == departmentId ? _self.departmentId : departmentId // ignore: cast_nullable_to_non_nullable
as String,departmentName: null == departmentName ? _self.departmentName : departmentName // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as UserRole,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as AccountStatus,activeDevices: null == activeDevices ? _self.activeDevices : activeDevices // ignore: cast_nullable_to_non_nullable
as int,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,positionId: freezed == positionId ? _self.positionId : positionId // ignore: cast_nullable_to_non_nullable
as String?,positionName: null == positionName ? _self.positionName : positionName // ignore: cast_nullable_to_non_nullable
as String,visibilityScopeOverride: freezed == visibilityScopeOverride ? _self.visibilityScopeOverride : visibilityScopeOverride // ignore: cast_nullable_to_non_nullable
as VisibilityScope?,visibleDepartmentIdsOverride: freezed == visibleDepartmentIdsOverride ? _self._visibleDepartmentIdsOverride : visibleDepartmentIdsOverride // ignore: cast_nullable_to_non_nullable
as List<String>?,effectiveVisibilityScope: null == effectiveVisibilityScope ? _self.effectiveVisibilityScope : effectiveVisibilityScope // ignore: cast_nullable_to_non_nullable
as VisibilityScope,avatarVersion: null == avatarVersion ? _self.avatarVersion : avatarVersion // ignore: cast_nullable_to_non_nullable
as int,presence: null == presence ? _self.presence : presence // ignore: cast_nullable_to_non_nullable
as PresenceStatus,storageQuotaBytes: null == storageQuotaBytes ? _self.storageQuotaBytes : storageQuotaBytes // ignore: cast_nullable_to_non_nullable
as int,storageUsedBytes: null == storageUsedBytes ? _self.storageUsedBytes : storageUsedBytes // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$ProvisionResult {

 String get userId; String get employeeCode; String get activationCode; DateTime get expiresAt;
/// Create a copy of ProvisionResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProvisionResultCopyWith<ProvisionResult> get copyWith => _$ProvisionResultCopyWithImpl<ProvisionResult>(this as ProvisionResult, _$identity);

  /// Serializes this ProvisionResult to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProvisionResult&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.employeeCode, employeeCode) || other.employeeCode == employeeCode)&&(identical(other.activationCode, activationCode) || other.activationCode == activationCode)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,employeeCode,activationCode,expiresAt);

@override
String toString() {
  return 'ProvisionResult(userId: $userId, employeeCode: $employeeCode, activationCode: $activationCode, expiresAt: $expiresAt)';
}


}

/// @nodoc
abstract mixin class $ProvisionResultCopyWith<$Res>  {
  factory $ProvisionResultCopyWith(ProvisionResult value, $Res Function(ProvisionResult) _then) = _$ProvisionResultCopyWithImpl;
@useResult
$Res call({
 String userId, String employeeCode, String activationCode, DateTime expiresAt
});




}
/// @nodoc
class _$ProvisionResultCopyWithImpl<$Res>
    implements $ProvisionResultCopyWith<$Res> {
  _$ProvisionResultCopyWithImpl(this._self, this._then);

  final ProvisionResult _self;
  final $Res Function(ProvisionResult) _then;

/// Create a copy of ProvisionResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? employeeCode = null,Object? activationCode = null,Object? expiresAt = null,}) {
  return _then(_self.copyWith(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,employeeCode: null == employeeCode ? _self.employeeCode : employeeCode // ignore: cast_nullable_to_non_nullable
as String,activationCode: null == activationCode ? _self.activationCode : activationCode // ignore: cast_nullable_to_non_nullable
as String,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [ProvisionResult].
extension ProvisionResultPatterns on ProvisionResult {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProvisionResult value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProvisionResult() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProvisionResult value)  $default,){
final _that = this;
switch (_that) {
case _ProvisionResult():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProvisionResult value)?  $default,){
final _that = this;
switch (_that) {
case _ProvisionResult() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String userId,  String employeeCode,  String activationCode,  DateTime expiresAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProvisionResult() when $default != null:
return $default(_that.userId,_that.employeeCode,_that.activationCode,_that.expiresAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String userId,  String employeeCode,  String activationCode,  DateTime expiresAt)  $default,) {final _that = this;
switch (_that) {
case _ProvisionResult():
return $default(_that.userId,_that.employeeCode,_that.activationCode,_that.expiresAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String userId,  String employeeCode,  String activationCode,  DateTime expiresAt)?  $default,) {final _that = this;
switch (_that) {
case _ProvisionResult() when $default != null:
return $default(_that.userId,_that.employeeCode,_that.activationCode,_that.expiresAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ProvisionResult implements ProvisionResult {
  const _ProvisionResult({required this.userId, required this.employeeCode, required this.activationCode, required this.expiresAt});
  factory _ProvisionResult.fromJson(Map<String, dynamic> json) => _$ProvisionResultFromJson(json);

@override final  String userId;
@override final  String employeeCode;
@override final  String activationCode;
@override final  DateTime expiresAt;

/// Create a copy of ProvisionResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProvisionResultCopyWith<_ProvisionResult> get copyWith => __$ProvisionResultCopyWithImpl<_ProvisionResult>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProvisionResultToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProvisionResult&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.employeeCode, employeeCode) || other.employeeCode == employeeCode)&&(identical(other.activationCode, activationCode) || other.activationCode == activationCode)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,employeeCode,activationCode,expiresAt);

@override
String toString() {
  return 'ProvisionResult(userId: $userId, employeeCode: $employeeCode, activationCode: $activationCode, expiresAt: $expiresAt)';
}


}

/// @nodoc
abstract mixin class _$ProvisionResultCopyWith<$Res> implements $ProvisionResultCopyWith<$Res> {
  factory _$ProvisionResultCopyWith(_ProvisionResult value, $Res Function(_ProvisionResult) _then) = __$ProvisionResultCopyWithImpl;
@override @useResult
$Res call({
 String userId, String employeeCode, String activationCode, DateTime expiresAt
});




}
/// @nodoc
class __$ProvisionResultCopyWithImpl<$Res>
    implements _$ProvisionResultCopyWith<$Res> {
  __$ProvisionResultCopyWithImpl(this._self, this._then);

  final _ProvisionResult _self;
  final $Res Function(_ProvisionResult) _then;

/// Create a copy of ProvisionResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? employeeCode = null,Object? activationCode = null,Object? expiresAt = null,}) {
  return _then(_ProvisionResult(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,employeeCode: null == employeeCode ? _self.employeeCode : employeeCode // ignore: cast_nullable_to_non_nullable
as String,activationCode: null == activationCode ? _self.activationCode : activationCode // ignore: cast_nullable_to_non_nullable
as String,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$AuditLogEntry {

 String get id; int get seqNo; String? get actorUserId; String? get actorEmployeeCode; String? get actorFullName; String? get actorDeviceId; String? get actorIp; String? get userAgent; String? get requestId; AuditCategory get category; AuditSeverity get severity; AuditOutcome get outcome; String get action; String get targetType; String? get targetId; String get metadataJson; String get prevHash; String get entryHash; DateTime get createdAt;
/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuditLogEntryCopyWith<AuditLogEntry> get copyWith => _$AuditLogEntryCopyWithImpl<AuditLogEntry>(this as AuditLogEntry, _$identity);

  /// Serializes this AuditLogEntry to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuditLogEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.seqNo, seqNo) || other.seqNo == seqNo)&&(identical(other.actorUserId, actorUserId) || other.actorUserId == actorUserId)&&(identical(other.actorEmployeeCode, actorEmployeeCode) || other.actorEmployeeCode == actorEmployeeCode)&&(identical(other.actorFullName, actorFullName) || other.actorFullName == actorFullName)&&(identical(other.actorDeviceId, actorDeviceId) || other.actorDeviceId == actorDeviceId)&&(identical(other.actorIp, actorIp) || other.actorIp == actorIp)&&(identical(other.userAgent, userAgent) || other.userAgent == userAgent)&&(identical(other.requestId, requestId) || other.requestId == requestId)&&(identical(other.category, category) || other.category == category)&&(identical(other.severity, severity) || other.severity == severity)&&(identical(other.outcome, outcome) || other.outcome == outcome)&&(identical(other.action, action) || other.action == action)&&(identical(other.targetType, targetType) || other.targetType == targetType)&&(identical(other.targetId, targetId) || other.targetId == targetId)&&(identical(other.metadataJson, metadataJson) || other.metadataJson == metadataJson)&&(identical(other.prevHash, prevHash) || other.prevHash == prevHash)&&(identical(other.entryHash, entryHash) || other.entryHash == entryHash)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,seqNo,actorUserId,actorEmployeeCode,actorFullName,actorDeviceId,actorIp,userAgent,requestId,category,severity,outcome,action,targetType,targetId,metadataJson,prevHash,entryHash,createdAt]);

@override
String toString() {
  return 'AuditLogEntry(id: $id, seqNo: $seqNo, actorUserId: $actorUserId, actorEmployeeCode: $actorEmployeeCode, actorFullName: $actorFullName, actorDeviceId: $actorDeviceId, actorIp: $actorIp, userAgent: $userAgent, requestId: $requestId, category: $category, severity: $severity, outcome: $outcome, action: $action, targetType: $targetType, targetId: $targetId, metadataJson: $metadataJson, prevHash: $prevHash, entryHash: $entryHash, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $AuditLogEntryCopyWith<$Res>  {
  factory $AuditLogEntryCopyWith(AuditLogEntry value, $Res Function(AuditLogEntry) _then) = _$AuditLogEntryCopyWithImpl;
@useResult
$Res call({
 String id, int seqNo, String? actorUserId, String? actorEmployeeCode, String? actorFullName, String? actorDeviceId, String? actorIp, String? userAgent, String? requestId, AuditCategory category, AuditSeverity severity, AuditOutcome outcome, String action, String targetType, String? targetId, String metadataJson, String prevHash, String entryHash, DateTime createdAt
});




}
/// @nodoc
class _$AuditLogEntryCopyWithImpl<$Res>
    implements $AuditLogEntryCopyWith<$Res> {
  _$AuditLogEntryCopyWithImpl(this._self, this._then);

  final AuditLogEntry _self;
  final $Res Function(AuditLogEntry) _then;

/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? seqNo = null,Object? actorUserId = freezed,Object? actorEmployeeCode = freezed,Object? actorFullName = freezed,Object? actorDeviceId = freezed,Object? actorIp = freezed,Object? userAgent = freezed,Object? requestId = freezed,Object? category = null,Object? severity = null,Object? outcome = null,Object? action = null,Object? targetType = null,Object? targetId = freezed,Object? metadataJson = null,Object? prevHash = null,Object? entryHash = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,seqNo: null == seqNo ? _self.seqNo : seqNo // ignore: cast_nullable_to_non_nullable
as int,actorUserId: freezed == actorUserId ? _self.actorUserId : actorUserId // ignore: cast_nullable_to_non_nullable
as String?,actorEmployeeCode: freezed == actorEmployeeCode ? _self.actorEmployeeCode : actorEmployeeCode // ignore: cast_nullable_to_non_nullable
as String?,actorFullName: freezed == actorFullName ? _self.actorFullName : actorFullName // ignore: cast_nullable_to_non_nullable
as String?,actorDeviceId: freezed == actorDeviceId ? _self.actorDeviceId : actorDeviceId // ignore: cast_nullable_to_non_nullable
as String?,actorIp: freezed == actorIp ? _self.actorIp : actorIp // ignore: cast_nullable_to_non_nullable
as String?,userAgent: freezed == userAgent ? _self.userAgent : userAgent // ignore: cast_nullable_to_non_nullable
as String?,requestId: freezed == requestId ? _self.requestId : requestId // ignore: cast_nullable_to_non_nullable
as String?,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as AuditCategory,severity: null == severity ? _self.severity : severity // ignore: cast_nullable_to_non_nullable
as AuditSeverity,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as AuditOutcome,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,targetType: null == targetType ? _self.targetType : targetType // ignore: cast_nullable_to_non_nullable
as String,targetId: freezed == targetId ? _self.targetId : targetId // ignore: cast_nullable_to_non_nullable
as String?,metadataJson: null == metadataJson ? _self.metadataJson : metadataJson // ignore: cast_nullable_to_non_nullable
as String,prevHash: null == prevHash ? _self.prevHash : prevHash // ignore: cast_nullable_to_non_nullable
as String,entryHash: null == entryHash ? _self.entryHash : entryHash // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [AuditLogEntry].
extension AuditLogEntryPatterns on AuditLogEntry {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AuditLogEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AuditLogEntry() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AuditLogEntry value)  $default,){
final _that = this;
switch (_that) {
case _AuditLogEntry():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AuditLogEntry value)?  $default,){
final _that = this;
switch (_that) {
case _AuditLogEntry() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  int seqNo,  String? actorUserId,  String? actorEmployeeCode,  String? actorFullName,  String? actorDeviceId,  String? actorIp,  String? userAgent,  String? requestId,  AuditCategory category,  AuditSeverity severity,  AuditOutcome outcome,  String action,  String targetType,  String? targetId,  String metadataJson,  String prevHash,  String entryHash,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AuditLogEntry() when $default != null:
return $default(_that.id,_that.seqNo,_that.actorUserId,_that.actorEmployeeCode,_that.actorFullName,_that.actorDeviceId,_that.actorIp,_that.userAgent,_that.requestId,_that.category,_that.severity,_that.outcome,_that.action,_that.targetType,_that.targetId,_that.metadataJson,_that.prevHash,_that.entryHash,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  int seqNo,  String? actorUserId,  String? actorEmployeeCode,  String? actorFullName,  String? actorDeviceId,  String? actorIp,  String? userAgent,  String? requestId,  AuditCategory category,  AuditSeverity severity,  AuditOutcome outcome,  String action,  String targetType,  String? targetId,  String metadataJson,  String prevHash,  String entryHash,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _AuditLogEntry():
return $default(_that.id,_that.seqNo,_that.actorUserId,_that.actorEmployeeCode,_that.actorFullName,_that.actorDeviceId,_that.actorIp,_that.userAgent,_that.requestId,_that.category,_that.severity,_that.outcome,_that.action,_that.targetType,_that.targetId,_that.metadataJson,_that.prevHash,_that.entryHash,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  int seqNo,  String? actorUserId,  String? actorEmployeeCode,  String? actorFullName,  String? actorDeviceId,  String? actorIp,  String? userAgent,  String? requestId,  AuditCategory category,  AuditSeverity severity,  AuditOutcome outcome,  String action,  String targetType,  String? targetId,  String metadataJson,  String prevHash,  String entryHash,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _AuditLogEntry() when $default != null:
return $default(_that.id,_that.seqNo,_that.actorUserId,_that.actorEmployeeCode,_that.actorFullName,_that.actorDeviceId,_that.actorIp,_that.userAgent,_that.requestId,_that.category,_that.severity,_that.outcome,_that.action,_that.targetType,_that.targetId,_that.metadataJson,_that.prevHash,_that.entryHash,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AuditLogEntry implements AuditLogEntry {
  const _AuditLogEntry({required this.id, this.seqNo = 0, this.actorUserId, this.actorEmployeeCode, this.actorFullName, this.actorDeviceId, this.actorIp, this.userAgent, this.requestId, this.category = AuditCategory.system, this.severity = AuditSeverity.info, this.outcome = AuditOutcome.success, required this.action, required this.targetType, this.targetId, required this.metadataJson, this.prevHash = '', this.entryHash = '', required this.createdAt});
  factory _AuditLogEntry.fromJson(Map<String, dynamic> json) => _$AuditLogEntryFromJson(json);

@override final  String id;
@override@JsonKey() final  int seqNo;
@override final  String? actorUserId;
@override final  String? actorEmployeeCode;
@override final  String? actorFullName;
@override final  String? actorDeviceId;
@override final  String? actorIp;
@override final  String? userAgent;
@override final  String? requestId;
@override@JsonKey() final  AuditCategory category;
@override@JsonKey() final  AuditSeverity severity;
@override@JsonKey() final  AuditOutcome outcome;
@override final  String action;
@override final  String targetType;
@override final  String? targetId;
@override final  String metadataJson;
@override@JsonKey() final  String prevHash;
@override@JsonKey() final  String entryHash;
@override final  DateTime createdAt;

/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AuditLogEntryCopyWith<_AuditLogEntry> get copyWith => __$AuditLogEntryCopyWithImpl<_AuditLogEntry>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AuditLogEntryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AuditLogEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.seqNo, seqNo) || other.seqNo == seqNo)&&(identical(other.actorUserId, actorUserId) || other.actorUserId == actorUserId)&&(identical(other.actorEmployeeCode, actorEmployeeCode) || other.actorEmployeeCode == actorEmployeeCode)&&(identical(other.actorFullName, actorFullName) || other.actorFullName == actorFullName)&&(identical(other.actorDeviceId, actorDeviceId) || other.actorDeviceId == actorDeviceId)&&(identical(other.actorIp, actorIp) || other.actorIp == actorIp)&&(identical(other.userAgent, userAgent) || other.userAgent == userAgent)&&(identical(other.requestId, requestId) || other.requestId == requestId)&&(identical(other.category, category) || other.category == category)&&(identical(other.severity, severity) || other.severity == severity)&&(identical(other.outcome, outcome) || other.outcome == outcome)&&(identical(other.action, action) || other.action == action)&&(identical(other.targetType, targetType) || other.targetType == targetType)&&(identical(other.targetId, targetId) || other.targetId == targetId)&&(identical(other.metadataJson, metadataJson) || other.metadataJson == metadataJson)&&(identical(other.prevHash, prevHash) || other.prevHash == prevHash)&&(identical(other.entryHash, entryHash) || other.entryHash == entryHash)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,seqNo,actorUserId,actorEmployeeCode,actorFullName,actorDeviceId,actorIp,userAgent,requestId,category,severity,outcome,action,targetType,targetId,metadataJson,prevHash,entryHash,createdAt]);

@override
String toString() {
  return 'AuditLogEntry(id: $id, seqNo: $seqNo, actorUserId: $actorUserId, actorEmployeeCode: $actorEmployeeCode, actorFullName: $actorFullName, actorDeviceId: $actorDeviceId, actorIp: $actorIp, userAgent: $userAgent, requestId: $requestId, category: $category, severity: $severity, outcome: $outcome, action: $action, targetType: $targetType, targetId: $targetId, metadataJson: $metadataJson, prevHash: $prevHash, entryHash: $entryHash, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$AuditLogEntryCopyWith<$Res> implements $AuditLogEntryCopyWith<$Res> {
  factory _$AuditLogEntryCopyWith(_AuditLogEntry value, $Res Function(_AuditLogEntry) _then) = __$AuditLogEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, int seqNo, String? actorUserId, String? actorEmployeeCode, String? actorFullName, String? actorDeviceId, String? actorIp, String? userAgent, String? requestId, AuditCategory category, AuditSeverity severity, AuditOutcome outcome, String action, String targetType, String? targetId, String metadataJson, String prevHash, String entryHash, DateTime createdAt
});




}
/// @nodoc
class __$AuditLogEntryCopyWithImpl<$Res>
    implements _$AuditLogEntryCopyWith<$Res> {
  __$AuditLogEntryCopyWithImpl(this._self, this._then);

  final _AuditLogEntry _self;
  final $Res Function(_AuditLogEntry) _then;

/// Create a copy of AuditLogEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? seqNo = null,Object? actorUserId = freezed,Object? actorEmployeeCode = freezed,Object? actorFullName = freezed,Object? actorDeviceId = freezed,Object? actorIp = freezed,Object? userAgent = freezed,Object? requestId = freezed,Object? category = null,Object? severity = null,Object? outcome = null,Object? action = null,Object? targetType = null,Object? targetId = freezed,Object? metadataJson = null,Object? prevHash = null,Object? entryHash = null,Object? createdAt = null,}) {
  return _then(_AuditLogEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,seqNo: null == seqNo ? _self.seqNo : seqNo // ignore: cast_nullable_to_non_nullable
as int,actorUserId: freezed == actorUserId ? _self.actorUserId : actorUserId // ignore: cast_nullable_to_non_nullable
as String?,actorEmployeeCode: freezed == actorEmployeeCode ? _self.actorEmployeeCode : actorEmployeeCode // ignore: cast_nullable_to_non_nullable
as String?,actorFullName: freezed == actorFullName ? _self.actorFullName : actorFullName // ignore: cast_nullable_to_non_nullable
as String?,actorDeviceId: freezed == actorDeviceId ? _self.actorDeviceId : actorDeviceId // ignore: cast_nullable_to_non_nullable
as String?,actorIp: freezed == actorIp ? _self.actorIp : actorIp // ignore: cast_nullable_to_non_nullable
as String?,userAgent: freezed == userAgent ? _self.userAgent : userAgent // ignore: cast_nullable_to_non_nullable
as String?,requestId: freezed == requestId ? _self.requestId : requestId // ignore: cast_nullable_to_non_nullable
as String?,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as AuditCategory,severity: null == severity ? _self.severity : severity // ignore: cast_nullable_to_non_nullable
as AuditSeverity,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as AuditOutcome,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,targetType: null == targetType ? _self.targetType : targetType // ignore: cast_nullable_to_non_nullable
as String,targetId: freezed == targetId ? _self.targetId : targetId // ignore: cast_nullable_to_non_nullable
as String?,metadataJson: null == metadataJson ? _self.metadataJson : metadataJson // ignore: cast_nullable_to_non_nullable
as String,prevHash: null == prevHash ? _self.prevHash : prevHash // ignore: cast_nullable_to_non_nullable
as String,entryHash: null == entryHash ? _self.entryHash : entryHash // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
