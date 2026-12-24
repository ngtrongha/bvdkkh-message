// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'message.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
MessageBody _$MessageBodyFromJson(
  Map<String, dynamic> json
) {
        switch (json['runtimeType']) {
                  case 'text':
          return TextMessageBody.fromJson(
            json
          );
                case 'image':
          return ImageMessageBody.fromJson(
            json
          );
                case 'file':
          return FileMessageBody.fromJson(
            json
          );
                case 'voice':
          return VoiceMessageBody.fromJson(
            json
          );
                case 'urgentAlert':
          return UrgentAlertMessageBody.fromJson(
            json
          );
                case 'recalled':
          return RecalledMessageBody.fromJson(
            json
          );
        
          default:
            throw CheckedFromJsonException(
  json,
  'runtimeType',
  'MessageBody',
  'Invalid union type "${json['runtimeType']}"!'
);
        }
      
}

/// @nodoc
mixin _$MessageBody {



  /// Serializes this MessageBody to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MessageBody);
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'MessageBody()';
}


}

/// @nodoc
class $MessageBodyCopyWith<$Res>  {
$MessageBodyCopyWith(MessageBody _, $Res Function(MessageBody) __);
}


/// Adds pattern-matching-related methods to [MessageBody].
extension MessageBodyPatterns on MessageBody {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( TextMessageBody value)?  text,TResult Function( ImageMessageBody value)?  image,TResult Function( FileMessageBody value)?  file,TResult Function( VoiceMessageBody value)?  voice,TResult Function( UrgentAlertMessageBody value)?  urgentAlert,TResult Function( RecalledMessageBody value)?  recalled,required TResult orElse(),}){
final _that = this;
switch (_that) {
case TextMessageBody() when text != null:
return text(_that);case ImageMessageBody() when image != null:
return image(_that);case FileMessageBody() when file != null:
return file(_that);case VoiceMessageBody() when voice != null:
return voice(_that);case UrgentAlertMessageBody() when urgentAlert != null:
return urgentAlert(_that);case RecalledMessageBody() when recalled != null:
return recalled(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( TextMessageBody value)  text,required TResult Function( ImageMessageBody value)  image,required TResult Function( FileMessageBody value)  file,required TResult Function( VoiceMessageBody value)  voice,required TResult Function( UrgentAlertMessageBody value)  urgentAlert,required TResult Function( RecalledMessageBody value)  recalled,}){
final _that = this;
switch (_that) {
case TextMessageBody():
return text(_that);case ImageMessageBody():
return image(_that);case FileMessageBody():
return file(_that);case VoiceMessageBody():
return voice(_that);case UrgentAlertMessageBody():
return urgentAlert(_that);case RecalledMessageBody():
return recalled(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( TextMessageBody value)?  text,TResult? Function( ImageMessageBody value)?  image,TResult? Function( FileMessageBody value)?  file,TResult? Function( VoiceMessageBody value)?  voice,TResult? Function( UrgentAlertMessageBody value)?  urgentAlert,TResult? Function( RecalledMessageBody value)?  recalled,}){
final _that = this;
switch (_that) {
case TextMessageBody() when text != null:
return text(_that);case ImageMessageBody() when image != null:
return image(_that);case FileMessageBody() when file != null:
return file(_that);case VoiceMessageBody() when voice != null:
return voice(_that);case UrgentAlertMessageBody() when urgentAlert != null:
return urgentAlert(_that);case RecalledMessageBody() when recalled != null:
return recalled(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String text)?  text,TResult Function( String fileName,  int sizeBytes,  String? attachmentId,  String? mimeType,  String? sha256,  String? localPath)?  image,TResult Function( String fileName,  String mimeType,  int sizeBytes,  String? attachmentId,  String? sha256,  String? localPath)?  file,TResult Function( int durationSeconds,  String? fileName,  String? mimeType,  int? sizeBytes,  String? attachmentId,  String? sha256,  String? localPath)?  voice,TResult Function( String text,  bool acknowledged)?  urgentAlert,TResult Function()?  recalled,required TResult orElse(),}) {final _that = this;
switch (_that) {
case TextMessageBody() when text != null:
return text(_that.text);case ImageMessageBody() when image != null:
return image(_that.fileName,_that.sizeBytes,_that.attachmentId,_that.mimeType,_that.sha256,_that.localPath);case FileMessageBody() when file != null:
return file(_that.fileName,_that.mimeType,_that.sizeBytes,_that.attachmentId,_that.sha256,_that.localPath);case VoiceMessageBody() when voice != null:
return voice(_that.durationSeconds,_that.fileName,_that.mimeType,_that.sizeBytes,_that.attachmentId,_that.sha256,_that.localPath);case UrgentAlertMessageBody() when urgentAlert != null:
return urgentAlert(_that.text,_that.acknowledged);case RecalledMessageBody() when recalled != null:
return recalled();case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String text)  text,required TResult Function( String fileName,  int sizeBytes,  String? attachmentId,  String? mimeType,  String? sha256,  String? localPath)  image,required TResult Function( String fileName,  String mimeType,  int sizeBytes,  String? attachmentId,  String? sha256,  String? localPath)  file,required TResult Function( int durationSeconds,  String? fileName,  String? mimeType,  int? sizeBytes,  String? attachmentId,  String? sha256,  String? localPath)  voice,required TResult Function( String text,  bool acknowledged)  urgentAlert,required TResult Function()  recalled,}) {final _that = this;
switch (_that) {
case TextMessageBody():
return text(_that.text);case ImageMessageBody():
return image(_that.fileName,_that.sizeBytes,_that.attachmentId,_that.mimeType,_that.sha256,_that.localPath);case FileMessageBody():
return file(_that.fileName,_that.mimeType,_that.sizeBytes,_that.attachmentId,_that.sha256,_that.localPath);case VoiceMessageBody():
return voice(_that.durationSeconds,_that.fileName,_that.mimeType,_that.sizeBytes,_that.attachmentId,_that.sha256,_that.localPath);case UrgentAlertMessageBody():
return urgentAlert(_that.text,_that.acknowledged);case RecalledMessageBody():
return recalled();}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String text)?  text,TResult? Function( String fileName,  int sizeBytes,  String? attachmentId,  String? mimeType,  String? sha256,  String? localPath)?  image,TResult? Function( String fileName,  String mimeType,  int sizeBytes,  String? attachmentId,  String? sha256,  String? localPath)?  file,TResult? Function( int durationSeconds,  String? fileName,  String? mimeType,  int? sizeBytes,  String? attachmentId,  String? sha256,  String? localPath)?  voice,TResult? Function( String text,  bool acknowledged)?  urgentAlert,TResult? Function()?  recalled,}) {final _that = this;
switch (_that) {
case TextMessageBody() when text != null:
return text(_that.text);case ImageMessageBody() when image != null:
return image(_that.fileName,_that.sizeBytes,_that.attachmentId,_that.mimeType,_that.sha256,_that.localPath);case FileMessageBody() when file != null:
return file(_that.fileName,_that.mimeType,_that.sizeBytes,_that.attachmentId,_that.sha256,_that.localPath);case VoiceMessageBody() when voice != null:
return voice(_that.durationSeconds,_that.fileName,_that.mimeType,_that.sizeBytes,_that.attachmentId,_that.sha256,_that.localPath);case UrgentAlertMessageBody() when urgentAlert != null:
return urgentAlert(_that.text,_that.acknowledged);case RecalledMessageBody() when recalled != null:
return recalled();case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class TextMessageBody implements MessageBody {
  const TextMessageBody({required this.text, final  String? $type}): $type = $type ?? 'text';
  factory TextMessageBody.fromJson(Map<String, dynamic> json) => _$TextMessageBodyFromJson(json);

 final  String text;

@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TextMessageBodyCopyWith<TextMessageBody> get copyWith => _$TextMessageBodyCopyWithImpl<TextMessageBody>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TextMessageBodyToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TextMessageBody&&(identical(other.text, text) || other.text == text));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,text);

@override
String toString() {
  return 'MessageBody.text(text: $text)';
}


}

/// @nodoc
abstract mixin class $TextMessageBodyCopyWith<$Res> implements $MessageBodyCopyWith<$Res> {
  factory $TextMessageBodyCopyWith(TextMessageBody value, $Res Function(TextMessageBody) _then) = _$TextMessageBodyCopyWithImpl;
@useResult
$Res call({
 String text
});




}
/// @nodoc
class _$TextMessageBodyCopyWithImpl<$Res>
    implements $TextMessageBodyCopyWith<$Res> {
  _$TextMessageBodyCopyWithImpl(this._self, this._then);

  final TextMessageBody _self;
  final $Res Function(TextMessageBody) _then;

/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,}) {
  return _then(TextMessageBody(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
@JsonSerializable()

class ImageMessageBody implements MessageBody {
  const ImageMessageBody({required this.fileName, required this.sizeBytes, this.attachmentId, this.mimeType, this.sha256, this.localPath, final  String? $type}): $type = $type ?? 'image';
  factory ImageMessageBody.fromJson(Map<String, dynamic> json) => _$ImageMessageBodyFromJson(json);

 final  String fileName;
 final  int sizeBytes;
 final  String? attachmentId;
 final  String? mimeType;
 final  String? sha256;
 final  String? localPath;

@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ImageMessageBodyCopyWith<ImageMessageBody> get copyWith => _$ImageMessageBodyCopyWithImpl<ImageMessageBody>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ImageMessageBodyToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ImageMessageBody&&(identical(other.fileName, fileName) || other.fileName == fileName)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.attachmentId, attachmentId) || other.attachmentId == attachmentId)&&(identical(other.mimeType, mimeType) || other.mimeType == mimeType)&&(identical(other.sha256, sha256) || other.sha256 == sha256)&&(identical(other.localPath, localPath) || other.localPath == localPath));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,fileName,sizeBytes,attachmentId,mimeType,sha256,localPath);

@override
String toString() {
  return 'MessageBody.image(fileName: $fileName, sizeBytes: $sizeBytes, attachmentId: $attachmentId, mimeType: $mimeType, sha256: $sha256, localPath: $localPath)';
}


}

/// @nodoc
abstract mixin class $ImageMessageBodyCopyWith<$Res> implements $MessageBodyCopyWith<$Res> {
  factory $ImageMessageBodyCopyWith(ImageMessageBody value, $Res Function(ImageMessageBody) _then) = _$ImageMessageBodyCopyWithImpl;
@useResult
$Res call({
 String fileName, int sizeBytes, String? attachmentId, String? mimeType, String? sha256, String? localPath
});




}
/// @nodoc
class _$ImageMessageBodyCopyWithImpl<$Res>
    implements $ImageMessageBodyCopyWith<$Res> {
  _$ImageMessageBodyCopyWithImpl(this._self, this._then);

  final ImageMessageBody _self;
  final $Res Function(ImageMessageBody) _then;

/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? fileName = null,Object? sizeBytes = null,Object? attachmentId = freezed,Object? mimeType = freezed,Object? sha256 = freezed,Object? localPath = freezed,}) {
  return _then(ImageMessageBody(
fileName: null == fileName ? _self.fileName : fileName // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,attachmentId: freezed == attachmentId ? _self.attachmentId : attachmentId // ignore: cast_nullable_to_non_nullable
as String?,mimeType: freezed == mimeType ? _self.mimeType : mimeType // ignore: cast_nullable_to_non_nullable
as String?,sha256: freezed == sha256 ? _self.sha256 : sha256 // ignore: cast_nullable_to_non_nullable
as String?,localPath: freezed == localPath ? _self.localPath : localPath // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
@JsonSerializable()

class FileMessageBody implements MessageBody {
  const FileMessageBody({required this.fileName, required this.mimeType, required this.sizeBytes, this.attachmentId, this.sha256, this.localPath, final  String? $type}): $type = $type ?? 'file';
  factory FileMessageBody.fromJson(Map<String, dynamic> json) => _$FileMessageBodyFromJson(json);

 final  String fileName;
 final  String mimeType;
 final  int sizeBytes;
 final  String? attachmentId;
 final  String? sha256;
 final  String? localPath;

@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FileMessageBodyCopyWith<FileMessageBody> get copyWith => _$FileMessageBodyCopyWithImpl<FileMessageBody>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FileMessageBodyToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FileMessageBody&&(identical(other.fileName, fileName) || other.fileName == fileName)&&(identical(other.mimeType, mimeType) || other.mimeType == mimeType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.attachmentId, attachmentId) || other.attachmentId == attachmentId)&&(identical(other.sha256, sha256) || other.sha256 == sha256)&&(identical(other.localPath, localPath) || other.localPath == localPath));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,fileName,mimeType,sizeBytes,attachmentId,sha256,localPath);

@override
String toString() {
  return 'MessageBody.file(fileName: $fileName, mimeType: $mimeType, sizeBytes: $sizeBytes, attachmentId: $attachmentId, sha256: $sha256, localPath: $localPath)';
}


}

/// @nodoc
abstract mixin class $FileMessageBodyCopyWith<$Res> implements $MessageBodyCopyWith<$Res> {
  factory $FileMessageBodyCopyWith(FileMessageBody value, $Res Function(FileMessageBody) _then) = _$FileMessageBodyCopyWithImpl;
@useResult
$Res call({
 String fileName, String mimeType, int sizeBytes, String? attachmentId, String? sha256, String? localPath
});




}
/// @nodoc
class _$FileMessageBodyCopyWithImpl<$Res>
    implements $FileMessageBodyCopyWith<$Res> {
  _$FileMessageBodyCopyWithImpl(this._self, this._then);

  final FileMessageBody _self;
  final $Res Function(FileMessageBody) _then;

/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? fileName = null,Object? mimeType = null,Object? sizeBytes = null,Object? attachmentId = freezed,Object? sha256 = freezed,Object? localPath = freezed,}) {
  return _then(FileMessageBody(
fileName: null == fileName ? _self.fileName : fileName // ignore: cast_nullable_to_non_nullable
as String,mimeType: null == mimeType ? _self.mimeType : mimeType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,attachmentId: freezed == attachmentId ? _self.attachmentId : attachmentId // ignore: cast_nullable_to_non_nullable
as String?,sha256: freezed == sha256 ? _self.sha256 : sha256 // ignore: cast_nullable_to_non_nullable
as String?,localPath: freezed == localPath ? _self.localPath : localPath // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
@JsonSerializable()

class VoiceMessageBody implements MessageBody {
  const VoiceMessageBody({required this.durationSeconds, this.fileName, this.mimeType, this.sizeBytes, this.attachmentId, this.sha256, this.localPath, final  String? $type}): $type = $type ?? 'voice';
  factory VoiceMessageBody.fromJson(Map<String, dynamic> json) => _$VoiceMessageBodyFromJson(json);

 final  int durationSeconds;
 final  String? fileName;
 final  String? mimeType;
 final  int? sizeBytes;
 final  String? attachmentId;
 final  String? sha256;
 final  String? localPath;

@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VoiceMessageBodyCopyWith<VoiceMessageBody> get copyWith => _$VoiceMessageBodyCopyWithImpl<VoiceMessageBody>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$VoiceMessageBodyToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VoiceMessageBody&&(identical(other.durationSeconds, durationSeconds) || other.durationSeconds == durationSeconds)&&(identical(other.fileName, fileName) || other.fileName == fileName)&&(identical(other.mimeType, mimeType) || other.mimeType == mimeType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.attachmentId, attachmentId) || other.attachmentId == attachmentId)&&(identical(other.sha256, sha256) || other.sha256 == sha256)&&(identical(other.localPath, localPath) || other.localPath == localPath));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,durationSeconds,fileName,mimeType,sizeBytes,attachmentId,sha256,localPath);

@override
String toString() {
  return 'MessageBody.voice(durationSeconds: $durationSeconds, fileName: $fileName, mimeType: $mimeType, sizeBytes: $sizeBytes, attachmentId: $attachmentId, sha256: $sha256, localPath: $localPath)';
}


}

/// @nodoc
abstract mixin class $VoiceMessageBodyCopyWith<$Res> implements $MessageBodyCopyWith<$Res> {
  factory $VoiceMessageBodyCopyWith(VoiceMessageBody value, $Res Function(VoiceMessageBody) _then) = _$VoiceMessageBodyCopyWithImpl;
@useResult
$Res call({
 int durationSeconds, String? fileName, String? mimeType, int? sizeBytes, String? attachmentId, String? sha256, String? localPath
});




}
/// @nodoc
class _$VoiceMessageBodyCopyWithImpl<$Res>
    implements $VoiceMessageBodyCopyWith<$Res> {
  _$VoiceMessageBodyCopyWithImpl(this._self, this._then);

  final VoiceMessageBody _self;
  final $Res Function(VoiceMessageBody) _then;

/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? durationSeconds = null,Object? fileName = freezed,Object? mimeType = freezed,Object? sizeBytes = freezed,Object? attachmentId = freezed,Object? sha256 = freezed,Object? localPath = freezed,}) {
  return _then(VoiceMessageBody(
durationSeconds: null == durationSeconds ? _self.durationSeconds : durationSeconds // ignore: cast_nullable_to_non_nullable
as int,fileName: freezed == fileName ? _self.fileName : fileName // ignore: cast_nullable_to_non_nullable
as String?,mimeType: freezed == mimeType ? _self.mimeType : mimeType // ignore: cast_nullable_to_non_nullable
as String?,sizeBytes: freezed == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int?,attachmentId: freezed == attachmentId ? _self.attachmentId : attachmentId // ignore: cast_nullable_to_non_nullable
as String?,sha256: freezed == sha256 ? _self.sha256 : sha256 // ignore: cast_nullable_to_non_nullable
as String?,localPath: freezed == localPath ? _self.localPath : localPath // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
@JsonSerializable()

class UrgentAlertMessageBody implements MessageBody {
  const UrgentAlertMessageBody({required this.text, this.acknowledged = false, final  String? $type}): $type = $type ?? 'urgentAlert';
  factory UrgentAlertMessageBody.fromJson(Map<String, dynamic> json) => _$UrgentAlertMessageBodyFromJson(json);

 final  String text;
@JsonKey() final  bool acknowledged;

@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UrgentAlertMessageBodyCopyWith<UrgentAlertMessageBody> get copyWith => _$UrgentAlertMessageBodyCopyWithImpl<UrgentAlertMessageBody>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$UrgentAlertMessageBodyToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UrgentAlertMessageBody&&(identical(other.text, text) || other.text == text)&&(identical(other.acknowledged, acknowledged) || other.acknowledged == acknowledged));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,text,acknowledged);

@override
String toString() {
  return 'MessageBody.urgentAlert(text: $text, acknowledged: $acknowledged)';
}


}

/// @nodoc
abstract mixin class $UrgentAlertMessageBodyCopyWith<$Res> implements $MessageBodyCopyWith<$Res> {
  factory $UrgentAlertMessageBodyCopyWith(UrgentAlertMessageBody value, $Res Function(UrgentAlertMessageBody) _then) = _$UrgentAlertMessageBodyCopyWithImpl;
@useResult
$Res call({
 String text, bool acknowledged
});




}
/// @nodoc
class _$UrgentAlertMessageBodyCopyWithImpl<$Res>
    implements $UrgentAlertMessageBodyCopyWith<$Res> {
  _$UrgentAlertMessageBodyCopyWithImpl(this._self, this._then);

  final UrgentAlertMessageBody _self;
  final $Res Function(UrgentAlertMessageBody) _then;

/// Create a copy of MessageBody
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,Object? acknowledged = null,}) {
  return _then(UrgentAlertMessageBody(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,acknowledged: null == acknowledged ? _self.acknowledged : acknowledged // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
@JsonSerializable()

class RecalledMessageBody implements MessageBody {
  const RecalledMessageBody({final  String? $type}): $type = $type ?? 'recalled';
  factory RecalledMessageBody.fromJson(Map<String, dynamic> json) => _$RecalledMessageBodyFromJson(json);



@JsonKey(name: 'runtimeType')
final String $type;



@override
Map<String, dynamic> toJson() {
  return _$RecalledMessageBodyToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RecalledMessageBody);
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'MessageBody.recalled()';
}


}





/// @nodoc
mixin _$ChatMessage {

 String get id; String get conversationId; String get clientMsgId; String get senderId; String get senderName; int get seqId; MessageBody get body; DeliveryStatus get status; DateTime get createdAt; String? get replyToId; bool get isUrgent;
/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatMessageCopyWith<ChatMessage> get copyWith => _$ChatMessageCopyWithImpl<ChatMessage>(this as ChatMessage, _$identity);

  /// Serializes this ChatMessage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatMessage&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.clientMsgId, clientMsgId) || other.clientMsgId == clientMsgId)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.senderName, senderName) || other.senderName == senderName)&&(identical(other.seqId, seqId) || other.seqId == seqId)&&(identical(other.body, body) || other.body == body)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.replyToId, replyToId) || other.replyToId == replyToId)&&(identical(other.isUrgent, isUrgent) || other.isUrgent == isUrgent));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,clientMsgId,senderId,senderName,seqId,body,status,createdAt,replyToId,isUrgent);

@override
String toString() {
  return 'ChatMessage(id: $id, conversationId: $conversationId, clientMsgId: $clientMsgId, senderId: $senderId, senderName: $senderName, seqId: $seqId, body: $body, status: $status, createdAt: $createdAt, replyToId: $replyToId, isUrgent: $isUrgent)';
}


}

/// @nodoc
abstract mixin class $ChatMessageCopyWith<$Res>  {
  factory $ChatMessageCopyWith(ChatMessage value, $Res Function(ChatMessage) _then) = _$ChatMessageCopyWithImpl;
@useResult
$Res call({
 String id, String conversationId, String clientMsgId, String senderId, String senderName, int seqId, MessageBody body, DeliveryStatus status, DateTime createdAt, String? replyToId, bool isUrgent
});


$MessageBodyCopyWith<$Res> get body;

}
/// @nodoc
class _$ChatMessageCopyWithImpl<$Res>
    implements $ChatMessageCopyWith<$Res> {
  _$ChatMessageCopyWithImpl(this._self, this._then);

  final ChatMessage _self;
  final $Res Function(ChatMessage) _then;

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? conversationId = null,Object? clientMsgId = null,Object? senderId = null,Object? senderName = null,Object? seqId = null,Object? body = null,Object? status = null,Object? createdAt = null,Object? replyToId = freezed,Object? isUrgent = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,clientMsgId: null == clientMsgId ? _self.clientMsgId : clientMsgId // ignore: cast_nullable_to_non_nullable
as String,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,senderName: null == senderName ? _self.senderName : senderName // ignore: cast_nullable_to_non_nullable
as String,seqId: null == seqId ? _self.seqId : seqId // ignore: cast_nullable_to_non_nullable
as int,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as MessageBody,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DeliveryStatus,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,isUrgent: null == isUrgent ? _self.isUrgent : isUrgent // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MessageBodyCopyWith<$Res> get body {
  
  return $MessageBodyCopyWith<$Res>(_self.body, (value) {
    return _then(_self.copyWith(body: value));
  });
}
}


/// Adds pattern-matching-related methods to [ChatMessage].
extension ChatMessagePatterns on ChatMessage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatMessage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatMessage value)  $default,){
final _that = this;
switch (_that) {
case _ChatMessage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatMessage value)?  $default,){
final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String conversationId,  String clientMsgId,  String senderId,  String senderName,  int seqId,  MessageBody body,  DeliveryStatus status,  DateTime createdAt,  String? replyToId,  bool isUrgent)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that.id,_that.conversationId,_that.clientMsgId,_that.senderId,_that.senderName,_that.seqId,_that.body,_that.status,_that.createdAt,_that.replyToId,_that.isUrgent);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String conversationId,  String clientMsgId,  String senderId,  String senderName,  int seqId,  MessageBody body,  DeliveryStatus status,  DateTime createdAt,  String? replyToId,  bool isUrgent)  $default,) {final _that = this;
switch (_that) {
case _ChatMessage():
return $default(_that.id,_that.conversationId,_that.clientMsgId,_that.senderId,_that.senderName,_that.seqId,_that.body,_that.status,_that.createdAt,_that.replyToId,_that.isUrgent);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String conversationId,  String clientMsgId,  String senderId,  String senderName,  int seqId,  MessageBody body,  DeliveryStatus status,  DateTime createdAt,  String? replyToId,  bool isUrgent)?  $default,) {final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that.id,_that.conversationId,_that.clientMsgId,_that.senderId,_that.senderName,_that.seqId,_that.body,_that.status,_that.createdAt,_that.replyToId,_that.isUrgent);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatMessage implements ChatMessage {
  const _ChatMessage({required this.id, required this.conversationId, required this.clientMsgId, required this.senderId, required this.senderName, required this.seqId, required this.body, required this.status, required this.createdAt, this.replyToId, this.isUrgent = false});
  factory _ChatMessage.fromJson(Map<String, dynamic> json) => _$ChatMessageFromJson(json);

@override final  String id;
@override final  String conversationId;
@override final  String clientMsgId;
@override final  String senderId;
@override final  String senderName;
@override final  int seqId;
@override final  MessageBody body;
@override final  DeliveryStatus status;
@override final  DateTime createdAt;
@override final  String? replyToId;
@override@JsonKey() final  bool isUrgent;

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatMessageCopyWith<_ChatMessage> get copyWith => __$ChatMessageCopyWithImpl<_ChatMessage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatMessageToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatMessage&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.clientMsgId, clientMsgId) || other.clientMsgId == clientMsgId)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.senderName, senderName) || other.senderName == senderName)&&(identical(other.seqId, seqId) || other.seqId == seqId)&&(identical(other.body, body) || other.body == body)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.replyToId, replyToId) || other.replyToId == replyToId)&&(identical(other.isUrgent, isUrgent) || other.isUrgent == isUrgent));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,clientMsgId,senderId,senderName,seqId,body,status,createdAt,replyToId,isUrgent);

@override
String toString() {
  return 'ChatMessage(id: $id, conversationId: $conversationId, clientMsgId: $clientMsgId, senderId: $senderId, senderName: $senderName, seqId: $seqId, body: $body, status: $status, createdAt: $createdAt, replyToId: $replyToId, isUrgent: $isUrgent)';
}


}

/// @nodoc
abstract mixin class _$ChatMessageCopyWith<$Res> implements $ChatMessageCopyWith<$Res> {
  factory _$ChatMessageCopyWith(_ChatMessage value, $Res Function(_ChatMessage) _then) = __$ChatMessageCopyWithImpl;
@override @useResult
$Res call({
 String id, String conversationId, String clientMsgId, String senderId, String senderName, int seqId, MessageBody body, DeliveryStatus status, DateTime createdAt, String? replyToId, bool isUrgent
});


@override $MessageBodyCopyWith<$Res> get body;

}
/// @nodoc
class __$ChatMessageCopyWithImpl<$Res>
    implements _$ChatMessageCopyWith<$Res> {
  __$ChatMessageCopyWithImpl(this._self, this._then);

  final _ChatMessage _self;
  final $Res Function(_ChatMessage) _then;

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? conversationId = null,Object? clientMsgId = null,Object? senderId = null,Object? senderName = null,Object? seqId = null,Object? body = null,Object? status = null,Object? createdAt = null,Object? replyToId = freezed,Object? isUrgent = null,}) {
  return _then(_ChatMessage(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,clientMsgId: null == clientMsgId ? _self.clientMsgId : clientMsgId // ignore: cast_nullable_to_non_nullable
as String,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,senderName: null == senderName ? _self.senderName : senderName // ignore: cast_nullable_to_non_nullable
as String,seqId: null == seqId ? _self.seqId : seqId // ignore: cast_nullable_to_non_nullable
as int,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as MessageBody,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DeliveryStatus,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,isUrgent: null == isUrgent ? _self.isUrgent : isUrgent // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MessageBodyCopyWith<$Res> get body {
  
  return $MessageBodyCopyWith<$Res>(_self.body, (value) {
    return _then(_self.copyWith(body: value));
  });
}
}

// dart format on
