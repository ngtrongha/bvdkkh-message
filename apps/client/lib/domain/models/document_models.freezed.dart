// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'document_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$StorageQuotaInfo {

 int get usedBytes; int get quotaBytes; int get fileCount; int get folderCount;
/// Create a copy of StorageQuotaInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StorageQuotaInfoCopyWith<StorageQuotaInfo> get copyWith => _$StorageQuotaInfoCopyWithImpl<StorageQuotaInfo>(this as StorageQuotaInfo, _$identity);

  /// Serializes this StorageQuotaInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StorageQuotaInfo&&(identical(other.usedBytes, usedBytes) || other.usedBytes == usedBytes)&&(identical(other.quotaBytes, quotaBytes) || other.quotaBytes == quotaBytes)&&(identical(other.fileCount, fileCount) || other.fileCount == fileCount)&&(identical(other.folderCount, folderCount) || other.folderCount == folderCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,usedBytes,quotaBytes,fileCount,folderCount);

@override
String toString() {
  return 'StorageQuotaInfo(usedBytes: $usedBytes, quotaBytes: $quotaBytes, fileCount: $fileCount, folderCount: $folderCount)';
}


}

/// @nodoc
abstract mixin class $StorageQuotaInfoCopyWith<$Res>  {
  factory $StorageQuotaInfoCopyWith(StorageQuotaInfo value, $Res Function(StorageQuotaInfo) _then) = _$StorageQuotaInfoCopyWithImpl;
@useResult
$Res call({
 int usedBytes, int quotaBytes, int fileCount, int folderCount
});




}
/// @nodoc
class _$StorageQuotaInfoCopyWithImpl<$Res>
    implements $StorageQuotaInfoCopyWith<$Res> {
  _$StorageQuotaInfoCopyWithImpl(this._self, this._then);

  final StorageQuotaInfo _self;
  final $Res Function(StorageQuotaInfo) _then;

/// Create a copy of StorageQuotaInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? usedBytes = null,Object? quotaBytes = null,Object? fileCount = null,Object? folderCount = null,}) {
  return _then(_self.copyWith(
usedBytes: null == usedBytes ? _self.usedBytes : usedBytes // ignore: cast_nullable_to_non_nullable
as int,quotaBytes: null == quotaBytes ? _self.quotaBytes : quotaBytes // ignore: cast_nullable_to_non_nullable
as int,fileCount: null == fileCount ? _self.fileCount : fileCount // ignore: cast_nullable_to_non_nullable
as int,folderCount: null == folderCount ? _self.folderCount : folderCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [StorageQuotaInfo].
extension StorageQuotaInfoPatterns on StorageQuotaInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StorageQuotaInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StorageQuotaInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StorageQuotaInfo value)  $default,){
final _that = this;
switch (_that) {
case _StorageQuotaInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StorageQuotaInfo value)?  $default,){
final _that = this;
switch (_that) {
case _StorageQuotaInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int usedBytes,  int quotaBytes,  int fileCount,  int folderCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StorageQuotaInfo() when $default != null:
return $default(_that.usedBytes,_that.quotaBytes,_that.fileCount,_that.folderCount);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int usedBytes,  int quotaBytes,  int fileCount,  int folderCount)  $default,) {final _that = this;
switch (_that) {
case _StorageQuotaInfo():
return $default(_that.usedBytes,_that.quotaBytes,_that.fileCount,_that.folderCount);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int usedBytes,  int quotaBytes,  int fileCount,  int folderCount)?  $default,) {final _that = this;
switch (_that) {
case _StorageQuotaInfo() when $default != null:
return $default(_that.usedBytes,_that.quotaBytes,_that.fileCount,_that.folderCount);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StorageQuotaInfo extends StorageQuotaInfo {
  const _StorageQuotaInfo({this.usedBytes = 0, this.quotaBytes = kDefaultStorageQuotaBytes, this.fileCount = 0, this.folderCount = 0}): super._();
  factory _StorageQuotaInfo.fromJson(Map<String, dynamic> json) => _$StorageQuotaInfoFromJson(json);

@override@JsonKey() final  int usedBytes;
@override@JsonKey() final  int quotaBytes;
@override@JsonKey() final  int fileCount;
@override@JsonKey() final  int folderCount;

/// Create a copy of StorageQuotaInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StorageQuotaInfoCopyWith<_StorageQuotaInfo> get copyWith => __$StorageQuotaInfoCopyWithImpl<_StorageQuotaInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StorageQuotaInfoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StorageQuotaInfo&&(identical(other.usedBytes, usedBytes) || other.usedBytes == usedBytes)&&(identical(other.quotaBytes, quotaBytes) || other.quotaBytes == quotaBytes)&&(identical(other.fileCount, fileCount) || other.fileCount == fileCount)&&(identical(other.folderCount, folderCount) || other.folderCount == folderCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,usedBytes,quotaBytes,fileCount,folderCount);

@override
String toString() {
  return 'StorageQuotaInfo(usedBytes: $usedBytes, quotaBytes: $quotaBytes, fileCount: $fileCount, folderCount: $folderCount)';
}


}

/// @nodoc
abstract mixin class _$StorageQuotaInfoCopyWith<$Res> implements $StorageQuotaInfoCopyWith<$Res> {
  factory _$StorageQuotaInfoCopyWith(_StorageQuotaInfo value, $Res Function(_StorageQuotaInfo) _then) = __$StorageQuotaInfoCopyWithImpl;
@override @useResult
$Res call({
 int usedBytes, int quotaBytes, int fileCount, int folderCount
});




}
/// @nodoc
class __$StorageQuotaInfoCopyWithImpl<$Res>
    implements _$StorageQuotaInfoCopyWith<$Res> {
  __$StorageQuotaInfoCopyWithImpl(this._self, this._then);

  final _StorageQuotaInfo _self;
  final $Res Function(_StorageQuotaInfo) _then;

/// Create a copy of StorageQuotaInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? usedBytes = null,Object? quotaBytes = null,Object? fileCount = null,Object? folderCount = null,}) {
  return _then(_StorageQuotaInfo(
usedBytes: null == usedBytes ? _self.usedBytes : usedBytes // ignore: cast_nullable_to_non_nullable
as int,quotaBytes: null == quotaBytes ? _self.quotaBytes : quotaBytes // ignore: cast_nullable_to_non_nullable
as int,fileCount: null == fileCount ? _self.fileCount : fileCount // ignore: cast_nullable_to_non_nullable
as int,folderCount: null == folderCount ? _self.folderCount : folderCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$PersonalFolder {

 String get id; String? get parentId; String get name; DateTime get createdAt; DateTime get updatedAt;
/// Create a copy of PersonalFolder
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PersonalFolderCopyWith<PersonalFolder> get copyWith => _$PersonalFolderCopyWithImpl<PersonalFolder>(this as PersonalFolder, _$identity);

  /// Serializes this PersonalFolder to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PersonalFolder&&(identical(other.id, id) || other.id == id)&&(identical(other.parentId, parentId) || other.parentId == parentId)&&(identical(other.name, name) || other.name == name)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,parentId,name,createdAt,updatedAt);

@override
String toString() {
  return 'PersonalFolder(id: $id, parentId: $parentId, name: $name, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class $PersonalFolderCopyWith<$Res>  {
  factory $PersonalFolderCopyWith(PersonalFolder value, $Res Function(PersonalFolder) _then) = _$PersonalFolderCopyWithImpl;
@useResult
$Res call({
 String id, String? parentId, String name, DateTime createdAt, DateTime updatedAt
});




}
/// @nodoc
class _$PersonalFolderCopyWithImpl<$Res>
    implements $PersonalFolderCopyWith<$Res> {
  _$PersonalFolderCopyWithImpl(this._self, this._then);

  final PersonalFolder _self;
  final $Res Function(PersonalFolder) _then;

/// Create a copy of PersonalFolder
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? parentId = freezed,Object? name = null,Object? createdAt = null,Object? updatedAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [PersonalFolder].
extension PersonalFolderPatterns on PersonalFolder {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PersonalFolder value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PersonalFolder() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PersonalFolder value)  $default,){
final _that = this;
switch (_that) {
case _PersonalFolder():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PersonalFolder value)?  $default,){
final _that = this;
switch (_that) {
case _PersonalFolder() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? parentId,  String name,  DateTime createdAt,  DateTime updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PersonalFolder() when $default != null:
return $default(_that.id,_that.parentId,_that.name,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? parentId,  String name,  DateTime createdAt,  DateTime updatedAt)  $default,) {final _that = this;
switch (_that) {
case _PersonalFolder():
return $default(_that.id,_that.parentId,_that.name,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? parentId,  String name,  DateTime createdAt,  DateTime updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _PersonalFolder() when $default != null:
return $default(_that.id,_that.parentId,_that.name,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PersonalFolder implements PersonalFolder {
  const _PersonalFolder({required this.id, this.parentId, required this.name, required this.createdAt, required this.updatedAt});
  factory _PersonalFolder.fromJson(Map<String, dynamic> json) => _$PersonalFolderFromJson(json);

@override final  String id;
@override final  String? parentId;
@override final  String name;
@override final  DateTime createdAt;
@override final  DateTime updatedAt;

/// Create a copy of PersonalFolder
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PersonalFolderCopyWith<_PersonalFolder> get copyWith => __$PersonalFolderCopyWithImpl<_PersonalFolder>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PersonalFolderToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PersonalFolder&&(identical(other.id, id) || other.id == id)&&(identical(other.parentId, parentId) || other.parentId == parentId)&&(identical(other.name, name) || other.name == name)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,parentId,name,createdAt,updatedAt);

@override
String toString() {
  return 'PersonalFolder(id: $id, parentId: $parentId, name: $name, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$PersonalFolderCopyWith<$Res> implements $PersonalFolderCopyWith<$Res> {
  factory _$PersonalFolderCopyWith(_PersonalFolder value, $Res Function(_PersonalFolder) _then) = __$PersonalFolderCopyWithImpl;
@override @useResult
$Res call({
 String id, String? parentId, String name, DateTime createdAt, DateTime updatedAt
});




}
/// @nodoc
class __$PersonalFolderCopyWithImpl<$Res>
    implements _$PersonalFolderCopyWith<$Res> {
  __$PersonalFolderCopyWithImpl(this._self, this._then);

  final _PersonalFolder _self;
  final $Res Function(_PersonalFolder) _then;

/// Create a copy of PersonalFolder
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? parentId = freezed,Object? name = null,Object? createdAt = null,Object? updatedAt = null,}) {
  return _then(_PersonalFolder(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$PersonalDocument {

 String get id; String? get folderId; String get name; String get mimeType; int get sizeBytes; String get sha256; String get scanStatus; String? get sourceAttachmentId; DateTime get createdAt; DateTime get updatedAt;
/// Create a copy of PersonalDocument
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PersonalDocumentCopyWith<PersonalDocument> get copyWith => _$PersonalDocumentCopyWithImpl<PersonalDocument>(this as PersonalDocument, _$identity);

  /// Serializes this PersonalDocument to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PersonalDocument&&(identical(other.id, id) || other.id == id)&&(identical(other.folderId, folderId) || other.folderId == folderId)&&(identical(other.name, name) || other.name == name)&&(identical(other.mimeType, mimeType) || other.mimeType == mimeType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.sha256, sha256) || other.sha256 == sha256)&&(identical(other.scanStatus, scanStatus) || other.scanStatus == scanStatus)&&(identical(other.sourceAttachmentId, sourceAttachmentId) || other.sourceAttachmentId == sourceAttachmentId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,folderId,name,mimeType,sizeBytes,sha256,scanStatus,sourceAttachmentId,createdAt,updatedAt);

@override
String toString() {
  return 'PersonalDocument(id: $id, folderId: $folderId, name: $name, mimeType: $mimeType, sizeBytes: $sizeBytes, sha256: $sha256, scanStatus: $scanStatus, sourceAttachmentId: $sourceAttachmentId, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class $PersonalDocumentCopyWith<$Res>  {
  factory $PersonalDocumentCopyWith(PersonalDocument value, $Res Function(PersonalDocument) _then) = _$PersonalDocumentCopyWithImpl;
@useResult
$Res call({
 String id, String? folderId, String name, String mimeType, int sizeBytes, String sha256, String scanStatus, String? sourceAttachmentId, DateTime createdAt, DateTime updatedAt
});




}
/// @nodoc
class _$PersonalDocumentCopyWithImpl<$Res>
    implements $PersonalDocumentCopyWith<$Res> {
  _$PersonalDocumentCopyWithImpl(this._self, this._then);

  final PersonalDocument _self;
  final $Res Function(PersonalDocument) _then;

/// Create a copy of PersonalDocument
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? folderId = freezed,Object? name = null,Object? mimeType = null,Object? sizeBytes = null,Object? sha256 = null,Object? scanStatus = null,Object? sourceAttachmentId = freezed,Object? createdAt = null,Object? updatedAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,folderId: freezed == folderId ? _self.folderId : folderId // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,mimeType: null == mimeType ? _self.mimeType : mimeType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,sha256: null == sha256 ? _self.sha256 : sha256 // ignore: cast_nullable_to_non_nullable
as String,scanStatus: null == scanStatus ? _self.scanStatus : scanStatus // ignore: cast_nullable_to_non_nullable
as String,sourceAttachmentId: freezed == sourceAttachmentId ? _self.sourceAttachmentId : sourceAttachmentId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [PersonalDocument].
extension PersonalDocumentPatterns on PersonalDocument {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PersonalDocument value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PersonalDocument() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PersonalDocument value)  $default,){
final _that = this;
switch (_that) {
case _PersonalDocument():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PersonalDocument value)?  $default,){
final _that = this;
switch (_that) {
case _PersonalDocument() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? folderId,  String name,  String mimeType,  int sizeBytes,  String sha256,  String scanStatus,  String? sourceAttachmentId,  DateTime createdAt,  DateTime updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PersonalDocument() when $default != null:
return $default(_that.id,_that.folderId,_that.name,_that.mimeType,_that.sizeBytes,_that.sha256,_that.scanStatus,_that.sourceAttachmentId,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? folderId,  String name,  String mimeType,  int sizeBytes,  String sha256,  String scanStatus,  String? sourceAttachmentId,  DateTime createdAt,  DateTime updatedAt)  $default,) {final _that = this;
switch (_that) {
case _PersonalDocument():
return $default(_that.id,_that.folderId,_that.name,_that.mimeType,_that.sizeBytes,_that.sha256,_that.scanStatus,_that.sourceAttachmentId,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? folderId,  String name,  String mimeType,  int sizeBytes,  String sha256,  String scanStatus,  String? sourceAttachmentId,  DateTime createdAt,  DateTime updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _PersonalDocument() when $default != null:
return $default(_that.id,_that.folderId,_that.name,_that.mimeType,_that.sizeBytes,_that.sha256,_that.scanStatus,_that.sourceAttachmentId,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PersonalDocument extends PersonalDocument {
  const _PersonalDocument({required this.id, this.folderId, required this.name, required this.mimeType, required this.sizeBytes, this.sha256 = '', this.scanStatus = 'clean', this.sourceAttachmentId, required this.createdAt, required this.updatedAt}): super._();
  factory _PersonalDocument.fromJson(Map<String, dynamic> json) => _$PersonalDocumentFromJson(json);

@override final  String id;
@override final  String? folderId;
@override final  String name;
@override final  String mimeType;
@override final  int sizeBytes;
@override@JsonKey() final  String sha256;
@override@JsonKey() final  String scanStatus;
@override final  String? sourceAttachmentId;
@override final  DateTime createdAt;
@override final  DateTime updatedAt;

/// Create a copy of PersonalDocument
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PersonalDocumentCopyWith<_PersonalDocument> get copyWith => __$PersonalDocumentCopyWithImpl<_PersonalDocument>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PersonalDocumentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PersonalDocument&&(identical(other.id, id) || other.id == id)&&(identical(other.folderId, folderId) || other.folderId == folderId)&&(identical(other.name, name) || other.name == name)&&(identical(other.mimeType, mimeType) || other.mimeType == mimeType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.sha256, sha256) || other.sha256 == sha256)&&(identical(other.scanStatus, scanStatus) || other.scanStatus == scanStatus)&&(identical(other.sourceAttachmentId, sourceAttachmentId) || other.sourceAttachmentId == sourceAttachmentId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,folderId,name,mimeType,sizeBytes,sha256,scanStatus,sourceAttachmentId,createdAt,updatedAt);

@override
String toString() {
  return 'PersonalDocument(id: $id, folderId: $folderId, name: $name, mimeType: $mimeType, sizeBytes: $sizeBytes, sha256: $sha256, scanStatus: $scanStatus, sourceAttachmentId: $sourceAttachmentId, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$PersonalDocumentCopyWith<$Res> implements $PersonalDocumentCopyWith<$Res> {
  factory _$PersonalDocumentCopyWith(_PersonalDocument value, $Res Function(_PersonalDocument) _then) = __$PersonalDocumentCopyWithImpl;
@override @useResult
$Res call({
 String id, String? folderId, String name, String mimeType, int sizeBytes, String sha256, String scanStatus, String? sourceAttachmentId, DateTime createdAt, DateTime updatedAt
});




}
/// @nodoc
class __$PersonalDocumentCopyWithImpl<$Res>
    implements _$PersonalDocumentCopyWith<$Res> {
  __$PersonalDocumentCopyWithImpl(this._self, this._then);

  final _PersonalDocument _self;
  final $Res Function(_PersonalDocument) _then;

/// Create a copy of PersonalDocument
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? folderId = freezed,Object? name = null,Object? mimeType = null,Object? sizeBytes = null,Object? sha256 = null,Object? scanStatus = null,Object? sourceAttachmentId = freezed,Object? createdAt = null,Object? updatedAt = null,}) {
  return _then(_PersonalDocument(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,folderId: freezed == folderId ? _self.folderId : folderId // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,mimeType: null == mimeType ? _self.mimeType : mimeType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,sha256: null == sha256 ? _self.sha256 : sha256 // ignore: cast_nullable_to_non_nullable
as String,scanStatus: null == scanStatus ? _self.scanStatus : scanStatus // ignore: cast_nullable_to_non_nullable
as String,sourceAttachmentId: freezed == sourceAttachmentId ? _self.sourceAttachmentId : sourceAttachmentId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$DocumentsWorkspace {

 StorageQuotaInfo get quota; List<PersonalFolder> get folders; List<PersonalDocument> get documents;
/// Create a copy of DocumentsWorkspace
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DocumentsWorkspaceCopyWith<DocumentsWorkspace> get copyWith => _$DocumentsWorkspaceCopyWithImpl<DocumentsWorkspace>(this as DocumentsWorkspace, _$identity);

  /// Serializes this DocumentsWorkspace to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DocumentsWorkspace&&(identical(other.quota, quota) || other.quota == quota)&&const DeepCollectionEquality().equals(other.folders, folders)&&const DeepCollectionEquality().equals(other.documents, documents));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,quota,const DeepCollectionEquality().hash(folders),const DeepCollectionEquality().hash(documents));

@override
String toString() {
  return 'DocumentsWorkspace(quota: $quota, folders: $folders, documents: $documents)';
}


}

/// @nodoc
abstract mixin class $DocumentsWorkspaceCopyWith<$Res>  {
  factory $DocumentsWorkspaceCopyWith(DocumentsWorkspace value, $Res Function(DocumentsWorkspace) _then) = _$DocumentsWorkspaceCopyWithImpl;
@useResult
$Res call({
 StorageQuotaInfo quota, List<PersonalFolder> folders, List<PersonalDocument> documents
});


$StorageQuotaInfoCopyWith<$Res> get quota;

}
/// @nodoc
class _$DocumentsWorkspaceCopyWithImpl<$Res>
    implements $DocumentsWorkspaceCopyWith<$Res> {
  _$DocumentsWorkspaceCopyWithImpl(this._self, this._then);

  final DocumentsWorkspace _self;
  final $Res Function(DocumentsWorkspace) _then;

/// Create a copy of DocumentsWorkspace
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? quota = null,Object? folders = null,Object? documents = null,}) {
  return _then(_self.copyWith(
quota: null == quota ? _self.quota : quota // ignore: cast_nullable_to_non_nullable
as StorageQuotaInfo,folders: null == folders ? _self.folders : folders // ignore: cast_nullable_to_non_nullable
as List<PersonalFolder>,documents: null == documents ? _self.documents : documents // ignore: cast_nullable_to_non_nullable
as List<PersonalDocument>,
  ));
}
/// Create a copy of DocumentsWorkspace
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$StorageQuotaInfoCopyWith<$Res> get quota {
  
  return $StorageQuotaInfoCopyWith<$Res>(_self.quota, (value) {
    return _then(_self.copyWith(quota: value));
  });
}
}


/// Adds pattern-matching-related methods to [DocumentsWorkspace].
extension DocumentsWorkspacePatterns on DocumentsWorkspace {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DocumentsWorkspace value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DocumentsWorkspace() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DocumentsWorkspace value)  $default,){
final _that = this;
switch (_that) {
case _DocumentsWorkspace():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DocumentsWorkspace value)?  $default,){
final _that = this;
switch (_that) {
case _DocumentsWorkspace() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( StorageQuotaInfo quota,  List<PersonalFolder> folders,  List<PersonalDocument> documents)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DocumentsWorkspace() when $default != null:
return $default(_that.quota,_that.folders,_that.documents);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( StorageQuotaInfo quota,  List<PersonalFolder> folders,  List<PersonalDocument> documents)  $default,) {final _that = this;
switch (_that) {
case _DocumentsWorkspace():
return $default(_that.quota,_that.folders,_that.documents);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( StorageQuotaInfo quota,  List<PersonalFolder> folders,  List<PersonalDocument> documents)?  $default,) {final _that = this;
switch (_that) {
case _DocumentsWorkspace() when $default != null:
return $default(_that.quota,_that.folders,_that.documents);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DocumentsWorkspace implements DocumentsWorkspace {
  const _DocumentsWorkspace({required this.quota, final  List<PersonalFolder> folders = const <PersonalFolder>[], final  List<PersonalDocument> documents = const <PersonalDocument>[]}): _folders = folders,_documents = documents;
  factory _DocumentsWorkspace.fromJson(Map<String, dynamic> json) => _$DocumentsWorkspaceFromJson(json);

@override final  StorageQuotaInfo quota;
 final  List<PersonalFolder> _folders;
@override@JsonKey() List<PersonalFolder> get folders {
  if (_folders is EqualUnmodifiableListView) return _folders;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_folders);
}

 final  List<PersonalDocument> _documents;
@override@JsonKey() List<PersonalDocument> get documents {
  if (_documents is EqualUnmodifiableListView) return _documents;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_documents);
}


/// Create a copy of DocumentsWorkspace
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DocumentsWorkspaceCopyWith<_DocumentsWorkspace> get copyWith => __$DocumentsWorkspaceCopyWithImpl<_DocumentsWorkspace>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DocumentsWorkspaceToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _DocumentsWorkspace&&(identical(other.quota, quota) || other.quota == quota)&&const DeepCollectionEquality().equals(other._folders, _folders)&&const DeepCollectionEquality().equals(other._documents, _documents));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,quota,const DeepCollectionEquality().hash(_folders),const DeepCollectionEquality().hash(_documents));

@override
String toString() {
  return 'DocumentsWorkspace(quota: $quota, folders: $folders, documents: $documents)';
}


}

/// @nodoc
abstract mixin class _$DocumentsWorkspaceCopyWith<$Res> implements $DocumentsWorkspaceCopyWith<$Res> {
  factory _$DocumentsWorkspaceCopyWith(_DocumentsWorkspace value, $Res Function(_DocumentsWorkspace) _then) = __$DocumentsWorkspaceCopyWithImpl;
@override @useResult
$Res call({
 StorageQuotaInfo quota, List<PersonalFolder> folders, List<PersonalDocument> documents
});


@override $StorageQuotaInfoCopyWith<$Res> get quota;

}
/// @nodoc
class __$DocumentsWorkspaceCopyWithImpl<$Res>
    implements _$DocumentsWorkspaceCopyWith<$Res> {
  __$DocumentsWorkspaceCopyWithImpl(this._self, this._then);

  final _DocumentsWorkspace _self;
  final $Res Function(_DocumentsWorkspace) _then;

/// Create a copy of DocumentsWorkspace
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? quota = null,Object? folders = null,Object? documents = null,}) {
  return _then(_DocumentsWorkspace(
quota: null == quota ? _self.quota : quota // ignore: cast_nullable_to_non_nullable
as StorageQuotaInfo,folders: null == folders ? _self._folders : folders // ignore: cast_nullable_to_non_nullable
as List<PersonalFolder>,documents: null == documents ? _self._documents : documents // ignore: cast_nullable_to_non_nullable
as List<PersonalDocument>,
  ));
}

/// Create a copy of DocumentsWorkspace
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$StorageQuotaInfoCopyWith<$Res> get quota {
  
  return $StorageQuotaInfoCopyWith<$Res>(_self.quota, (value) {
    return _then(_self.copyWith(quota: value));
  });
}
}

// dart format on
