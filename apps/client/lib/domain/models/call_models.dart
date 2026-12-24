import 'package:freezed_annotation/freezed_annotation.dart';

part 'call_models.freezed.dart';

enum CallMediaType { audio, video }

enum CallDirection { outgoing, incoming }

@freezed
sealed class ActiveCallState with _$ActiveCallState {
  const factory ActiveCallState.idle() = CallIdle;

  const factory ActiveCallState.ringing({
    required String callId,
    required String conversationId,
    required String peerName,
    required CallMediaType mediaType,
    required CallDirection direction,
    String? roomName,
  }) = CallRinging;

  const factory ActiveCallState.connected({
    required String callId,
    required String conversationId,
    required String peerName,
    required CallMediaType mediaType,
    required String roomName,
    required String livekitUrl,
    @Default(false) bool muted,
    @Default(false) bool cameraOff,
    @Default(false) bool sharingScreen,
    @Default(1) int participantCount,
    @Default(false) bool isReconnecting,
    String? statusMessage,
    required DateTime connectedAt,
  }) = CallConnected;
}

@freezed
abstract class CallHistoryEntry with _$CallHistoryEntry {
  const factory CallHistoryEntry({
    required String id,
    required String conversationId,
    required String peerName,
    required CallMediaType mediaType,
    required CallDirection direction,
    required DateTime startedAt,
    required String outcome,
  }) = _CallHistoryEntry;
}
