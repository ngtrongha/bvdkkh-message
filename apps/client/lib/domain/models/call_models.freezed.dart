// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'call_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ActiveCallState {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ActiveCallState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'ActiveCallState()';
}


}

/// @nodoc
class $ActiveCallStateCopyWith<$Res>  {
$ActiveCallStateCopyWith(ActiveCallState _, $Res Function(ActiveCallState) __);
}


/// Adds pattern-matching-related methods to [ActiveCallState].
extension ActiveCallStatePatterns on ActiveCallState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( CallIdle value)?  idle,TResult Function( CallRinging value)?  ringing,TResult Function( CallConnected value)?  connected,required TResult orElse(),}){
final _that = this;
switch (_that) {
case CallIdle() when idle != null:
return idle(_that);case CallRinging() when ringing != null:
return ringing(_that);case CallConnected() when connected != null:
return connected(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( CallIdle value)  idle,required TResult Function( CallRinging value)  ringing,required TResult Function( CallConnected value)  connected,}){
final _that = this;
switch (_that) {
case CallIdle():
return idle(_that);case CallRinging():
return ringing(_that);case CallConnected():
return connected(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( CallIdle value)?  idle,TResult? Function( CallRinging value)?  ringing,TResult? Function( CallConnected value)?  connected,}){
final _that = this;
switch (_that) {
case CallIdle() when idle != null:
return idle(_that);case CallRinging() when ringing != null:
return ringing(_that);case CallConnected() when connected != null:
return connected(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  idle,TResult Function( String callId,  String conversationId,  String peerName,  CallMediaType mediaType,  CallDirection direction,  String? roomName)?  ringing,TResult Function( String callId,  String conversationId,  String peerName,  CallMediaType mediaType,  String roomName,  String livekitUrl,  bool muted,  bool cameraOff,  bool sharingScreen,  int participantCount,  bool isReconnecting,  String? statusMessage,  DateTime connectedAt)?  connected,required TResult orElse(),}) {final _that = this;
switch (_that) {
case CallIdle() when idle != null:
return idle();case CallRinging() when ringing != null:
return ringing(_that.callId,_that.conversationId,_that.peerName,_that.mediaType,_that.direction,_that.roomName);case CallConnected() when connected != null:
return connected(_that.callId,_that.conversationId,_that.peerName,_that.mediaType,_that.roomName,_that.livekitUrl,_that.muted,_that.cameraOff,_that.sharingScreen,_that.participantCount,_that.isReconnecting,_that.statusMessage,_that.connectedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  idle,required TResult Function( String callId,  String conversationId,  String peerName,  CallMediaType mediaType,  CallDirection direction,  String? roomName)  ringing,required TResult Function( String callId,  String conversationId,  String peerName,  CallMediaType mediaType,  String roomName,  String livekitUrl,  bool muted,  bool cameraOff,  bool sharingScreen,  int participantCount,  bool isReconnecting,  String? statusMessage,  DateTime connectedAt)  connected,}) {final _that = this;
switch (_that) {
case CallIdle():
return idle();case CallRinging():
return ringing(_that.callId,_that.conversationId,_that.peerName,_that.mediaType,_that.direction,_that.roomName);case CallConnected():
return connected(_that.callId,_that.conversationId,_that.peerName,_that.mediaType,_that.roomName,_that.livekitUrl,_that.muted,_that.cameraOff,_that.sharingScreen,_that.participantCount,_that.isReconnecting,_that.statusMessage,_that.connectedAt);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  idle,TResult? Function( String callId,  String conversationId,  String peerName,  CallMediaType mediaType,  CallDirection direction,  String? roomName)?  ringing,TResult? Function( String callId,  String conversationId,  String peerName,  CallMediaType mediaType,  String roomName,  String livekitUrl,  bool muted,  bool cameraOff,  bool sharingScreen,  int participantCount,  bool isReconnecting,  String? statusMessage,  DateTime connectedAt)?  connected,}) {final _that = this;
switch (_that) {
case CallIdle() when idle != null:
return idle();case CallRinging() when ringing != null:
return ringing(_that.callId,_that.conversationId,_that.peerName,_that.mediaType,_that.direction,_that.roomName);case CallConnected() when connected != null:
return connected(_that.callId,_that.conversationId,_that.peerName,_that.mediaType,_that.roomName,_that.livekitUrl,_that.muted,_that.cameraOff,_that.sharingScreen,_that.participantCount,_that.isReconnecting,_that.statusMessage,_that.connectedAt);case _:
  return null;

}
}

}

/// @nodoc


class CallIdle implements ActiveCallState {
  const CallIdle();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CallIdle);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'ActiveCallState.idle()';
}


}




/// @nodoc


class CallRinging implements ActiveCallState {
  const CallRinging({required this.callId, required this.conversationId, required this.peerName, required this.mediaType, required this.direction, this.roomName});
  

 final  String callId;
 final  String conversationId;
 final  String peerName;
 final  CallMediaType mediaType;
 final  CallDirection direction;
 final  String? roomName;

/// Create a copy of ActiveCallState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CallRingingCopyWith<CallRinging> get copyWith => _$CallRingingCopyWithImpl<CallRinging>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CallRinging&&(identical(other.callId, callId) || other.callId == callId)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.peerName, peerName) || other.peerName == peerName)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.direction, direction) || other.direction == direction)&&(identical(other.roomName, roomName) || other.roomName == roomName));
}


@override
int get hashCode => Object.hash(runtimeType,callId,conversationId,peerName,mediaType,direction,roomName);

@override
String toString() {
  return 'ActiveCallState.ringing(callId: $callId, conversationId: $conversationId, peerName: $peerName, mediaType: $mediaType, direction: $direction, roomName: $roomName)';
}


}

/// @nodoc
abstract mixin class $CallRingingCopyWith<$Res> implements $ActiveCallStateCopyWith<$Res> {
  factory $CallRingingCopyWith(CallRinging value, $Res Function(CallRinging) _then) = _$CallRingingCopyWithImpl;
@useResult
$Res call({
 String callId, String conversationId, String peerName, CallMediaType mediaType, CallDirection direction, String? roomName
});




}
/// @nodoc
class _$CallRingingCopyWithImpl<$Res>
    implements $CallRingingCopyWith<$Res> {
  _$CallRingingCopyWithImpl(this._self, this._then);

  final CallRinging _self;
  final $Res Function(CallRinging) _then;

/// Create a copy of ActiveCallState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? callId = null,Object? conversationId = null,Object? peerName = null,Object? mediaType = null,Object? direction = null,Object? roomName = freezed,}) {
  return _then(CallRinging(
callId: null == callId ? _self.callId : callId // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,peerName: null == peerName ? _self.peerName : peerName // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as CallMediaType,direction: null == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as CallDirection,roomName: freezed == roomName ? _self.roomName : roomName // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class CallConnected implements ActiveCallState {
  const CallConnected({required this.callId, required this.conversationId, required this.peerName, required this.mediaType, required this.roomName, required this.livekitUrl, this.muted = false, this.cameraOff = false, this.sharingScreen = false, this.participantCount = 1, this.isReconnecting = false, this.statusMessage, required this.connectedAt});
  

 final  String callId;
 final  String conversationId;
 final  String peerName;
 final  CallMediaType mediaType;
 final  String roomName;
 final  String livekitUrl;
@JsonKey() final  bool muted;
@JsonKey() final  bool cameraOff;
@JsonKey() final  bool sharingScreen;
@JsonKey() final  int participantCount;
@JsonKey() final  bool isReconnecting;
 final  String? statusMessage;
 final  DateTime connectedAt;

/// Create a copy of ActiveCallState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CallConnectedCopyWith<CallConnected> get copyWith => _$CallConnectedCopyWithImpl<CallConnected>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CallConnected&&(identical(other.callId, callId) || other.callId == callId)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.peerName, peerName) || other.peerName == peerName)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.roomName, roomName) || other.roomName == roomName)&&(identical(other.livekitUrl, livekitUrl) || other.livekitUrl == livekitUrl)&&(identical(other.muted, muted) || other.muted == muted)&&(identical(other.cameraOff, cameraOff) || other.cameraOff == cameraOff)&&(identical(other.sharingScreen, sharingScreen) || other.sharingScreen == sharingScreen)&&(identical(other.participantCount, participantCount) || other.participantCount == participantCount)&&(identical(other.isReconnecting, isReconnecting) || other.isReconnecting == isReconnecting)&&(identical(other.statusMessage, statusMessage) || other.statusMessage == statusMessage)&&(identical(other.connectedAt, connectedAt) || other.connectedAt == connectedAt));
}


@override
int get hashCode => Object.hash(runtimeType,callId,conversationId,peerName,mediaType,roomName,livekitUrl,muted,cameraOff,sharingScreen,participantCount,isReconnecting,statusMessage,connectedAt);

@override
String toString() {
  return 'ActiveCallState.connected(callId: $callId, conversationId: $conversationId, peerName: $peerName, mediaType: $mediaType, roomName: $roomName, livekitUrl: $livekitUrl, muted: $muted, cameraOff: $cameraOff, sharingScreen: $sharingScreen, participantCount: $participantCount, isReconnecting: $isReconnecting, statusMessage: $statusMessage, connectedAt: $connectedAt)';
}


}

/// @nodoc
abstract mixin class $CallConnectedCopyWith<$Res> implements $ActiveCallStateCopyWith<$Res> {
  factory $CallConnectedCopyWith(CallConnected value, $Res Function(CallConnected) _then) = _$CallConnectedCopyWithImpl;
@useResult
$Res call({
 String callId, String conversationId, String peerName, CallMediaType mediaType, String roomName, String livekitUrl, bool muted, bool cameraOff, bool sharingScreen, int participantCount, bool isReconnecting, String? statusMessage, DateTime connectedAt
});




}
/// @nodoc
class _$CallConnectedCopyWithImpl<$Res>
    implements $CallConnectedCopyWith<$Res> {
  _$CallConnectedCopyWithImpl(this._self, this._then);

  final CallConnected _self;
  final $Res Function(CallConnected) _then;

/// Create a copy of ActiveCallState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? callId = null,Object? conversationId = null,Object? peerName = null,Object? mediaType = null,Object? roomName = null,Object? livekitUrl = null,Object? muted = null,Object? cameraOff = null,Object? sharingScreen = null,Object? participantCount = null,Object? isReconnecting = null,Object? statusMessage = freezed,Object? connectedAt = null,}) {
  return _then(CallConnected(
callId: null == callId ? _self.callId : callId // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,peerName: null == peerName ? _self.peerName : peerName // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as CallMediaType,roomName: null == roomName ? _self.roomName : roomName // ignore: cast_nullable_to_non_nullable
as String,livekitUrl: null == livekitUrl ? _self.livekitUrl : livekitUrl // ignore: cast_nullable_to_non_nullable
as String,muted: null == muted ? _self.muted : muted // ignore: cast_nullable_to_non_nullable
as bool,cameraOff: null == cameraOff ? _self.cameraOff : cameraOff // ignore: cast_nullable_to_non_nullable
as bool,sharingScreen: null == sharingScreen ? _self.sharingScreen : sharingScreen // ignore: cast_nullable_to_non_nullable
as bool,participantCount: null == participantCount ? _self.participantCount : participantCount // ignore: cast_nullable_to_non_nullable
as int,isReconnecting: null == isReconnecting ? _self.isReconnecting : isReconnecting // ignore: cast_nullable_to_non_nullable
as bool,statusMessage: freezed == statusMessage ? _self.statusMessage : statusMessage // ignore: cast_nullable_to_non_nullable
as String?,connectedAt: null == connectedAt ? _self.connectedAt : connectedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

/// @nodoc
mixin _$CallHistoryEntry {

 String get id; String get conversationId; String get peerName; CallMediaType get mediaType; CallDirection get direction; DateTime get startedAt; String get outcome;
/// Create a copy of CallHistoryEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CallHistoryEntryCopyWith<CallHistoryEntry> get copyWith => _$CallHistoryEntryCopyWithImpl<CallHistoryEntry>(this as CallHistoryEntry, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CallHistoryEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.peerName, peerName) || other.peerName == peerName)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.direction, direction) || other.direction == direction)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.outcome, outcome) || other.outcome == outcome));
}


@override
int get hashCode => Object.hash(runtimeType,id,conversationId,peerName,mediaType,direction,startedAt,outcome);

@override
String toString() {
  return 'CallHistoryEntry(id: $id, conversationId: $conversationId, peerName: $peerName, mediaType: $mediaType, direction: $direction, startedAt: $startedAt, outcome: $outcome)';
}


}

/// @nodoc
abstract mixin class $CallHistoryEntryCopyWith<$Res>  {
  factory $CallHistoryEntryCopyWith(CallHistoryEntry value, $Res Function(CallHistoryEntry) _then) = _$CallHistoryEntryCopyWithImpl;
@useResult
$Res call({
 String id, String conversationId, String peerName, CallMediaType mediaType, CallDirection direction, DateTime startedAt, String outcome
});




}
/// @nodoc
class _$CallHistoryEntryCopyWithImpl<$Res>
    implements $CallHistoryEntryCopyWith<$Res> {
  _$CallHistoryEntryCopyWithImpl(this._self, this._then);

  final CallHistoryEntry _self;
  final $Res Function(CallHistoryEntry) _then;

/// Create a copy of CallHistoryEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? conversationId = null,Object? peerName = null,Object? mediaType = null,Object? direction = null,Object? startedAt = null,Object? outcome = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,peerName: null == peerName ? _self.peerName : peerName // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as CallMediaType,direction: null == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as CallDirection,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CallHistoryEntry].
extension CallHistoryEntryPatterns on CallHistoryEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CallHistoryEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CallHistoryEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CallHistoryEntry value)  $default,){
final _that = this;
switch (_that) {
case _CallHistoryEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CallHistoryEntry value)?  $default,){
final _that = this;
switch (_that) {
case _CallHistoryEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String conversationId,  String peerName,  CallMediaType mediaType,  CallDirection direction,  DateTime startedAt,  String outcome)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CallHistoryEntry() when $default != null:
return $default(_that.id,_that.conversationId,_that.peerName,_that.mediaType,_that.direction,_that.startedAt,_that.outcome);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String conversationId,  String peerName,  CallMediaType mediaType,  CallDirection direction,  DateTime startedAt,  String outcome)  $default,) {final _that = this;
switch (_that) {
case _CallHistoryEntry():
return $default(_that.id,_that.conversationId,_that.peerName,_that.mediaType,_that.direction,_that.startedAt,_that.outcome);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String conversationId,  String peerName,  CallMediaType mediaType,  CallDirection direction,  DateTime startedAt,  String outcome)?  $default,) {final _that = this;
switch (_that) {
case _CallHistoryEntry() when $default != null:
return $default(_that.id,_that.conversationId,_that.peerName,_that.mediaType,_that.direction,_that.startedAt,_that.outcome);case _:
  return null;

}
}

}

/// @nodoc


class _CallHistoryEntry implements CallHistoryEntry {
  const _CallHistoryEntry({required this.id, required this.conversationId, required this.peerName, required this.mediaType, required this.direction, required this.startedAt, required this.outcome});
  

@override final  String id;
@override final  String conversationId;
@override final  String peerName;
@override final  CallMediaType mediaType;
@override final  CallDirection direction;
@override final  DateTime startedAt;
@override final  String outcome;

/// Create a copy of CallHistoryEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CallHistoryEntryCopyWith<_CallHistoryEntry> get copyWith => __$CallHistoryEntryCopyWithImpl<_CallHistoryEntry>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CallHistoryEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.peerName, peerName) || other.peerName == peerName)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.direction, direction) || other.direction == direction)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.outcome, outcome) || other.outcome == outcome));
}


@override
int get hashCode => Object.hash(runtimeType,id,conversationId,peerName,mediaType,direction,startedAt,outcome);

@override
String toString() {
  return 'CallHistoryEntry(id: $id, conversationId: $conversationId, peerName: $peerName, mediaType: $mediaType, direction: $direction, startedAt: $startedAt, outcome: $outcome)';
}


}

/// @nodoc
abstract mixin class _$CallHistoryEntryCopyWith<$Res> implements $CallHistoryEntryCopyWith<$Res> {
  factory _$CallHistoryEntryCopyWith(_CallHistoryEntry value, $Res Function(_CallHistoryEntry) _then) = __$CallHistoryEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, String conversationId, String peerName, CallMediaType mediaType, CallDirection direction, DateTime startedAt, String outcome
});




}
/// @nodoc
class __$CallHistoryEntryCopyWithImpl<$Res>
    implements _$CallHistoryEntryCopyWith<$Res> {
  __$CallHistoryEntryCopyWithImpl(this._self, this._then);

  final _CallHistoryEntry _self;
  final $Res Function(_CallHistoryEntry) _then;

/// Create a copy of CallHistoryEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? conversationId = null,Object? peerName = null,Object? mediaType = null,Object? direction = null,Object? startedAt = null,Object? outcome = null,}) {
  return _then(_CallHistoryEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,peerName: null == peerName ? _self.peerName : peerName // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as CallMediaType,direction: null == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as CallDirection,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
