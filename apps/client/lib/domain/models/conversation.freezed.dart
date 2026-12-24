// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'conversation.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Conversation {

 String get id; ConversationType get type; String get title; String? get departmentId; String? get peerUserId; bool get isE2ee; int get lastSeqId; int get unreadCount; bool get pinned; bool get hasUrgentUnread; String? get lastMessagePreview; DateTime? get lastMessageAt;
/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConversationCopyWith<Conversation> get copyWith => _$ConversationCopyWithImpl<Conversation>(this as Conversation, _$identity);

  /// Serializes this Conversation to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Conversation&&(identical(other.id, id) || other.id == id)&&(identical(other.type, type) || other.type == type)&&(identical(other.title, title) || other.title == title)&&(identical(other.departmentId, departmentId) || other.departmentId == departmentId)&&(identical(other.peerUserId, peerUserId) || other.peerUserId == peerUserId)&&(identical(other.isE2ee, isE2ee) || other.isE2ee == isE2ee)&&(identical(other.lastSeqId, lastSeqId) || other.lastSeqId == lastSeqId)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.pinned, pinned) || other.pinned == pinned)&&(identical(other.hasUrgentUnread, hasUrgentUnread) || other.hasUrgentUnread == hasUrgentUnread)&&(identical(other.lastMessagePreview, lastMessagePreview) || other.lastMessagePreview == lastMessagePreview)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,type,title,departmentId,peerUserId,isE2ee,lastSeqId,unreadCount,pinned,hasUrgentUnread,lastMessagePreview,lastMessageAt);

@override
String toString() {
  return 'Conversation(id: $id, type: $type, title: $title, departmentId: $departmentId, peerUserId: $peerUserId, isE2ee: $isE2ee, lastSeqId: $lastSeqId, unreadCount: $unreadCount, pinned: $pinned, hasUrgentUnread: $hasUrgentUnread, lastMessagePreview: $lastMessagePreview, lastMessageAt: $lastMessageAt)';
}


}

/// @nodoc
abstract mixin class $ConversationCopyWith<$Res>  {
  factory $ConversationCopyWith(Conversation value, $Res Function(Conversation) _then) = _$ConversationCopyWithImpl;
@useResult
$Res call({
 String id, ConversationType type, String title, String? departmentId, String? peerUserId, bool isE2ee, int lastSeqId, int unreadCount, bool pinned, bool hasUrgentUnread, String? lastMessagePreview, DateTime? lastMessageAt
});




}
/// @nodoc
class _$ConversationCopyWithImpl<$Res>
    implements $ConversationCopyWith<$Res> {
  _$ConversationCopyWithImpl(this._self, this._then);

  final Conversation _self;
  final $Res Function(Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? type = null,Object? title = null,Object? departmentId = freezed,Object? peerUserId = freezed,Object? isE2ee = null,Object? lastSeqId = null,Object? unreadCount = null,Object? pinned = null,Object? hasUrgentUnread = null,Object? lastMessagePreview = freezed,Object? lastMessageAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ConversationType,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,departmentId: freezed == departmentId ? _self.departmentId : departmentId // ignore: cast_nullable_to_non_nullable
as String?,peerUserId: freezed == peerUserId ? _self.peerUserId : peerUserId // ignore: cast_nullable_to_non_nullable
as String?,isE2ee: null == isE2ee ? _self.isE2ee : isE2ee // ignore: cast_nullable_to_non_nullable
as bool,lastSeqId: null == lastSeqId ? _self.lastSeqId : lastSeqId // ignore: cast_nullable_to_non_nullable
as int,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,pinned: null == pinned ? _self.pinned : pinned // ignore: cast_nullable_to_non_nullable
as bool,hasUrgentUnread: null == hasUrgentUnread ? _self.hasUrgentUnread : hasUrgentUnread // ignore: cast_nullable_to_non_nullable
as bool,lastMessagePreview: freezed == lastMessagePreview ? _self.lastMessagePreview : lastMessagePreview // ignore: cast_nullable_to_non_nullable
as String?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [Conversation].
extension ConversationPatterns on Conversation {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Conversation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Conversation value)  $default,){
final _that = this;
switch (_that) {
case _Conversation():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Conversation value)?  $default,){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  ConversationType type,  String title,  String? departmentId,  String? peerUserId,  bool isE2ee,  int lastSeqId,  int unreadCount,  bool pinned,  bool hasUrgentUnread,  String? lastMessagePreview,  DateTime? lastMessageAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.type,_that.title,_that.departmentId,_that.peerUserId,_that.isE2ee,_that.lastSeqId,_that.unreadCount,_that.pinned,_that.hasUrgentUnread,_that.lastMessagePreview,_that.lastMessageAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  ConversationType type,  String title,  String? departmentId,  String? peerUserId,  bool isE2ee,  int lastSeqId,  int unreadCount,  bool pinned,  bool hasUrgentUnread,  String? lastMessagePreview,  DateTime? lastMessageAt)  $default,) {final _that = this;
switch (_that) {
case _Conversation():
return $default(_that.id,_that.type,_that.title,_that.departmentId,_that.peerUserId,_that.isE2ee,_that.lastSeqId,_that.unreadCount,_that.pinned,_that.hasUrgentUnread,_that.lastMessagePreview,_that.lastMessageAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  ConversationType type,  String title,  String? departmentId,  String? peerUserId,  bool isE2ee,  int lastSeqId,  int unreadCount,  bool pinned,  bool hasUrgentUnread,  String? lastMessagePreview,  DateTime? lastMessageAt)?  $default,) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.type,_that.title,_that.departmentId,_that.peerUserId,_that.isE2ee,_that.lastSeqId,_that.unreadCount,_that.pinned,_that.hasUrgentUnread,_that.lastMessagePreview,_that.lastMessageAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Conversation implements Conversation {
  const _Conversation({required this.id, required this.type, required this.title, this.departmentId, this.peerUserId, this.isE2ee = false, this.lastSeqId = 0, this.unreadCount = 0, this.pinned = false, this.hasUrgentUnread = false, this.lastMessagePreview, this.lastMessageAt});
  factory _Conversation.fromJson(Map<String, dynamic> json) => _$ConversationFromJson(json);

@override final  String id;
@override final  ConversationType type;
@override final  String title;
@override final  String? departmentId;
@override final  String? peerUserId;
@override@JsonKey() final  bool isE2ee;
@override@JsonKey() final  int lastSeqId;
@override@JsonKey() final  int unreadCount;
@override@JsonKey() final  bool pinned;
@override@JsonKey() final  bool hasUrgentUnread;
@override final  String? lastMessagePreview;
@override final  DateTime? lastMessageAt;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConversationCopyWith<_Conversation> get copyWith => __$ConversationCopyWithImpl<_Conversation>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConversationToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Conversation&&(identical(other.id, id) || other.id == id)&&(identical(other.type, type) || other.type == type)&&(identical(other.title, title) || other.title == title)&&(identical(other.departmentId, departmentId) || other.departmentId == departmentId)&&(identical(other.peerUserId, peerUserId) || other.peerUserId == peerUserId)&&(identical(other.isE2ee, isE2ee) || other.isE2ee == isE2ee)&&(identical(other.lastSeqId, lastSeqId) || other.lastSeqId == lastSeqId)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.pinned, pinned) || other.pinned == pinned)&&(identical(other.hasUrgentUnread, hasUrgentUnread) || other.hasUrgentUnread == hasUrgentUnread)&&(identical(other.lastMessagePreview, lastMessagePreview) || other.lastMessagePreview == lastMessagePreview)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,type,title,departmentId,peerUserId,isE2ee,lastSeqId,unreadCount,pinned,hasUrgentUnread,lastMessagePreview,lastMessageAt);

@override
String toString() {
  return 'Conversation(id: $id, type: $type, title: $title, departmentId: $departmentId, peerUserId: $peerUserId, isE2ee: $isE2ee, lastSeqId: $lastSeqId, unreadCount: $unreadCount, pinned: $pinned, hasUrgentUnread: $hasUrgentUnread, lastMessagePreview: $lastMessagePreview, lastMessageAt: $lastMessageAt)';
}


}

/// @nodoc
abstract mixin class _$ConversationCopyWith<$Res> implements $ConversationCopyWith<$Res> {
  factory _$ConversationCopyWith(_Conversation value, $Res Function(_Conversation) _then) = __$ConversationCopyWithImpl;
@override @useResult
$Res call({
 String id, ConversationType type, String title, String? departmentId, String? peerUserId, bool isE2ee, int lastSeqId, int unreadCount, bool pinned, bool hasUrgentUnread, String? lastMessagePreview, DateTime? lastMessageAt
});




}
/// @nodoc
class __$ConversationCopyWithImpl<$Res>
    implements _$ConversationCopyWith<$Res> {
  __$ConversationCopyWithImpl(this._self, this._then);

  final _Conversation _self;
  final $Res Function(_Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? type = null,Object? title = null,Object? departmentId = freezed,Object? peerUserId = freezed,Object? isE2ee = null,Object? lastSeqId = null,Object? unreadCount = null,Object? pinned = null,Object? hasUrgentUnread = null,Object? lastMessagePreview = freezed,Object? lastMessageAt = freezed,}) {
  return _then(_Conversation(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ConversationType,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,departmentId: freezed == departmentId ? _self.departmentId : departmentId // ignore: cast_nullable_to_non_nullable
as String?,peerUserId: freezed == peerUserId ? _self.peerUserId : peerUserId // ignore: cast_nullable_to_non_nullable
as String?,isE2ee: null == isE2ee ? _self.isE2ee : isE2ee // ignore: cast_nullable_to_non_nullable
as bool,lastSeqId: null == lastSeqId ? _self.lastSeqId : lastSeqId // ignore: cast_nullable_to_non_nullable
as int,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,pinned: null == pinned ? _self.pinned : pinned // ignore: cast_nullable_to_non_nullable
as bool,hasUrgentUnread: null == hasUrgentUnread ? _self.hasUrgentUnread : hasUrgentUnread // ignore: cast_nullable_to_non_nullable
as bool,lastMessagePreview: freezed == lastMessagePreview ? _self.lastMessagePreview : lastMessagePreview // ignore: cast_nullable_to_non_nullable
as String?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
