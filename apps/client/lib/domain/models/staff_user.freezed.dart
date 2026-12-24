// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'staff_user.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$StaffUser {

 String get id; String get employeeCode; String get fullName; String get title; String get departmentId; UserRole get role; PresenceStatus get presence; String? get positionId; String get positionName; int get avatarVersion; List<AppPermission> get permissions; VisibilityScope get effectiveVisibilityScope; List<String> get visibleDepartmentIds;
/// Create a copy of StaffUser
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StaffUserCopyWith<StaffUser> get copyWith => _$StaffUserCopyWithImpl<StaffUser>(this as StaffUser, _$identity);

  /// Serializes this StaffUser to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StaffUser&&(identical(other.id, id) || other.id == id)&&(identical(other.employeeCode, employeeCode) || other.employeeCode == employeeCode)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.title, title) || other.title == title)&&(identical(other.departmentId, departmentId) || other.departmentId == departmentId)&&(identical(other.role, role) || other.role == role)&&(identical(other.presence, presence) || other.presence == presence)&&(identical(other.positionId, positionId) || other.positionId == positionId)&&(identical(other.positionName, positionName) || other.positionName == positionName)&&(identical(other.avatarVersion, avatarVersion) || other.avatarVersion == avatarVersion)&&const DeepCollectionEquality().equals(other.permissions, permissions)&&(identical(other.effectiveVisibilityScope, effectiveVisibilityScope) || other.effectiveVisibilityScope == effectiveVisibilityScope)&&const DeepCollectionEquality().equals(other.visibleDepartmentIds, visibleDepartmentIds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,employeeCode,fullName,title,departmentId,role,presence,positionId,positionName,avatarVersion,const DeepCollectionEquality().hash(permissions),effectiveVisibilityScope,const DeepCollectionEquality().hash(visibleDepartmentIds));

@override
String toString() {
  return 'StaffUser(id: $id, employeeCode: $employeeCode, fullName: $fullName, title: $title, departmentId: $departmentId, role: $role, presence: $presence, positionId: $positionId, positionName: $positionName, avatarVersion: $avatarVersion, permissions: $permissions, effectiveVisibilityScope: $effectiveVisibilityScope, visibleDepartmentIds: $visibleDepartmentIds)';
}


}

/// @nodoc
abstract mixin class $StaffUserCopyWith<$Res>  {
  factory $StaffUserCopyWith(StaffUser value, $Res Function(StaffUser) _then) = _$StaffUserCopyWithImpl;
@useResult
$Res call({
 String id, String employeeCode, String fullName, String title, String departmentId, UserRole role, PresenceStatus presence, String? positionId, String positionName, int avatarVersion, List<AppPermission> permissions, VisibilityScope effectiveVisibilityScope, List<String> visibleDepartmentIds
});




}
/// @nodoc
class _$StaffUserCopyWithImpl<$Res>
    implements $StaffUserCopyWith<$Res> {
  _$StaffUserCopyWithImpl(this._self, this._then);

  final StaffUser _self;
  final $Res Function(StaffUser) _then;

/// Create a copy of StaffUser
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? employeeCode = null,Object? fullName = null,Object? title = null,Object? departmentId = null,Object? role = null,Object? presence = null,Object? positionId = freezed,Object? positionName = null,Object? avatarVersion = null,Object? permissions = null,Object? effectiveVisibilityScope = null,Object? visibleDepartmentIds = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,employeeCode: null == employeeCode ? _self.employeeCode : employeeCode // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,departmentId: null == departmentId ? _self.departmentId : departmentId // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as UserRole,presence: null == presence ? _self.presence : presence // ignore: cast_nullable_to_non_nullable
as PresenceStatus,positionId: freezed == positionId ? _self.positionId : positionId // ignore: cast_nullable_to_non_nullable
as String?,positionName: null == positionName ? _self.positionName : positionName // ignore: cast_nullable_to_non_nullable
as String,avatarVersion: null == avatarVersion ? _self.avatarVersion : avatarVersion // ignore: cast_nullable_to_non_nullable
as int,permissions: null == permissions ? _self.permissions : permissions // ignore: cast_nullable_to_non_nullable
as List<AppPermission>,effectiveVisibilityScope: null == effectiveVisibilityScope ? _self.effectiveVisibilityScope : effectiveVisibilityScope // ignore: cast_nullable_to_non_nullable
as VisibilityScope,visibleDepartmentIds: null == visibleDepartmentIds ? _self.visibleDepartmentIds : visibleDepartmentIds // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [StaffUser].
extension StaffUserPatterns on StaffUser {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StaffUser value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StaffUser() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StaffUser value)  $default,){
final _that = this;
switch (_that) {
case _StaffUser():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StaffUser value)?  $default,){
final _that = this;
switch (_that) {
case _StaffUser() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String employeeCode,  String fullName,  String title,  String departmentId,  UserRole role,  PresenceStatus presence,  String? positionId,  String positionName,  int avatarVersion,  List<AppPermission> permissions,  VisibilityScope effectiveVisibilityScope,  List<String> visibleDepartmentIds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StaffUser() when $default != null:
return $default(_that.id,_that.employeeCode,_that.fullName,_that.title,_that.departmentId,_that.role,_that.presence,_that.positionId,_that.positionName,_that.avatarVersion,_that.permissions,_that.effectiveVisibilityScope,_that.visibleDepartmentIds);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String employeeCode,  String fullName,  String title,  String departmentId,  UserRole role,  PresenceStatus presence,  String? positionId,  String positionName,  int avatarVersion,  List<AppPermission> permissions,  VisibilityScope effectiveVisibilityScope,  List<String> visibleDepartmentIds)  $default,) {final _that = this;
switch (_that) {
case _StaffUser():
return $default(_that.id,_that.employeeCode,_that.fullName,_that.title,_that.departmentId,_that.role,_that.presence,_that.positionId,_that.positionName,_that.avatarVersion,_that.permissions,_that.effectiveVisibilityScope,_that.visibleDepartmentIds);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String employeeCode,  String fullName,  String title,  String departmentId,  UserRole role,  PresenceStatus presence,  String? positionId,  String positionName,  int avatarVersion,  List<AppPermission> permissions,  VisibilityScope effectiveVisibilityScope,  List<String> visibleDepartmentIds)?  $default,) {final _that = this;
switch (_that) {
case _StaffUser() when $default != null:
return $default(_that.id,_that.employeeCode,_that.fullName,_that.title,_that.departmentId,_that.role,_that.presence,_that.positionId,_that.positionName,_that.avatarVersion,_that.permissions,_that.effectiveVisibilityScope,_that.visibleDepartmentIds);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StaffUser implements StaffUser {
  const _StaffUser({required this.id, required this.employeeCode, required this.fullName, required this.title, required this.departmentId, required this.role, this.presence = PresenceStatus.offline, this.positionId, this.positionName = '', this.avatarVersion = 0, final  List<AppPermission> permissions = const <AppPermission>[], this.effectiveVisibilityScope = VisibilityScope.sameDepartment, final  List<String> visibleDepartmentIds = const <String>[]}): _permissions = permissions,_visibleDepartmentIds = visibleDepartmentIds;
  factory _StaffUser.fromJson(Map<String, dynamic> json) => _$StaffUserFromJson(json);

@override final  String id;
@override final  String employeeCode;
@override final  String fullName;
@override final  String title;
@override final  String departmentId;
@override final  UserRole role;
@override@JsonKey() final  PresenceStatus presence;
@override final  String? positionId;
@override@JsonKey() final  String positionName;
@override@JsonKey() final  int avatarVersion;
 final  List<AppPermission> _permissions;
@override@JsonKey() List<AppPermission> get permissions {
  if (_permissions is EqualUnmodifiableListView) return _permissions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_permissions);
}

@override@JsonKey() final  VisibilityScope effectiveVisibilityScope;
 final  List<String> _visibleDepartmentIds;
@override@JsonKey() List<String> get visibleDepartmentIds {
  if (_visibleDepartmentIds is EqualUnmodifiableListView) return _visibleDepartmentIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_visibleDepartmentIds);
}


/// Create a copy of StaffUser
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StaffUserCopyWith<_StaffUser> get copyWith => __$StaffUserCopyWithImpl<_StaffUser>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StaffUserToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StaffUser&&(identical(other.id, id) || other.id == id)&&(identical(other.employeeCode, employeeCode) || other.employeeCode == employeeCode)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.title, title) || other.title == title)&&(identical(other.departmentId, departmentId) || other.departmentId == departmentId)&&(identical(other.role, role) || other.role == role)&&(identical(other.presence, presence) || other.presence == presence)&&(identical(other.positionId, positionId) || other.positionId == positionId)&&(identical(other.positionName, positionName) || other.positionName == positionName)&&(identical(other.avatarVersion, avatarVersion) || other.avatarVersion == avatarVersion)&&const DeepCollectionEquality().equals(other._permissions, _permissions)&&(identical(other.effectiveVisibilityScope, effectiveVisibilityScope) || other.effectiveVisibilityScope == effectiveVisibilityScope)&&const DeepCollectionEquality().equals(other._visibleDepartmentIds, _visibleDepartmentIds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,employeeCode,fullName,title,departmentId,role,presence,positionId,positionName,avatarVersion,const DeepCollectionEquality().hash(_permissions),effectiveVisibilityScope,const DeepCollectionEquality().hash(_visibleDepartmentIds));

@override
String toString() {
  return 'StaffUser(id: $id, employeeCode: $employeeCode, fullName: $fullName, title: $title, departmentId: $departmentId, role: $role, presence: $presence, positionId: $positionId, positionName: $positionName, avatarVersion: $avatarVersion, permissions: $permissions, effectiveVisibilityScope: $effectiveVisibilityScope, visibleDepartmentIds: $visibleDepartmentIds)';
}


}

/// @nodoc
abstract mixin class _$StaffUserCopyWith<$Res> implements $StaffUserCopyWith<$Res> {
  factory _$StaffUserCopyWith(_StaffUser value, $Res Function(_StaffUser) _then) = __$StaffUserCopyWithImpl;
@override @useResult
$Res call({
 String id, String employeeCode, String fullName, String title, String departmentId, UserRole role, PresenceStatus presence, String? positionId, String positionName, int avatarVersion, List<AppPermission> permissions, VisibilityScope effectiveVisibilityScope, List<String> visibleDepartmentIds
});




}
/// @nodoc
class __$StaffUserCopyWithImpl<$Res>
    implements _$StaffUserCopyWith<$Res> {
  __$StaffUserCopyWithImpl(this._self, this._then);

  final _StaffUser _self;
  final $Res Function(_StaffUser) _then;

/// Create a copy of StaffUser
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? employeeCode = null,Object? fullName = null,Object? title = null,Object? departmentId = null,Object? role = null,Object? presence = null,Object? positionId = freezed,Object? positionName = null,Object? avatarVersion = null,Object? permissions = null,Object? effectiveVisibilityScope = null,Object? visibleDepartmentIds = null,}) {
  return _then(_StaffUser(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,employeeCode: null == employeeCode ? _self.employeeCode : employeeCode // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,departmentId: null == departmentId ? _self.departmentId : departmentId // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as UserRole,presence: null == presence ? _self.presence : presence // ignore: cast_nullable_to_non_nullable
as PresenceStatus,positionId: freezed == positionId ? _self.positionId : positionId // ignore: cast_nullable_to_non_nullable
as String?,positionName: null == positionName ? _self.positionName : positionName // ignore: cast_nullable_to_non_nullable
as String,avatarVersion: null == avatarVersion ? _self.avatarVersion : avatarVersion // ignore: cast_nullable_to_non_nullable
as int,permissions: null == permissions ? _self._permissions : permissions // ignore: cast_nullable_to_non_nullable
as List<AppPermission>,effectiveVisibilityScope: null == effectiveVisibilityScope ? _self.effectiveVisibilityScope : effectiveVisibilityScope // ignore: cast_nullable_to_non_nullable
as VisibilityScope,visibleDepartmentIds: null == visibleDepartmentIds ? _self._visibleDepartmentIds : visibleDepartmentIds // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
