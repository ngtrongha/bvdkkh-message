import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import '../../../core/theme/app_theme.dart';
import '../../../domain/models/call_models.dart';
import '../providers/call_providers.dart';
import 'screen_share_picker_dialog.dart';

class IncomingCallOverlay extends HookConsumerWidget {
  const IncomingCallOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final callState = ref.watch(callControllerProvider);
    final expanded = useState(false);

    useEffect(() {
      if (callState is CallConnected &&
          (callState.mediaType == CallMediaType.video ||
              callState.sharingScreen)) {
        expanded.value = true;
      } else if (callState is CallIdle) {
        expanded.value = false;
      }
      return null;
    }, [
      callState is CallConnected,
      callState is CallIdle,
      callState is CallConnected ? callState.sharingScreen : false,
    ]);

    return switch (callState) {
      CallIdle() => const SizedBox.shrink(),
      CallRinging(:final peerName, :final mediaType) => Positioned(
        right: 24,
        bottom: 24,
        child: Container(
          width: 380,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.railNavy,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x28000000),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      mediaType == CallMediaType.video
                          ? Icons.videocam_outlined
                          : Icons.call_outlined,
                      size: 18,
                      color: AppTheme.leafGreen,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Cuộc gọi nội bộ đến',
                      style: TextStyle(color: AppTheme.onRailMuted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  peerName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.crimsonUrgent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () => ref
                            .read(callControllerProvider.notifier)
                            .declineIncoming(),
                        icon: const Icon(Icons.call_end_outlined, size: 16),
                        label: const Text('Từ chối'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.leafGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () => ref
                            .read(callControllerProvider.notifier)
                            .acceptIncoming(),
                        icon: const Icon(Icons.call_outlined, size: 16),
                        label: const Text('Nghe máy'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      CallConnected() => _ConnectedCallWindow(
        state: callState,
        expanded: expanded.value,
        onToggleExpanded: () => expanded.value = !expanded.value,
      ),
    };
  }
}

class _ConnectedCallWindow extends HookConsumerWidget {
  const _ConnectedCallWindow({
    required this.state,
    required this.expanded,
    required this.onToggleExpanded,
  });

  final CallConnected state;
  final bool expanded;
  final VoidCallback onToggleExpanded;

  String _formatElapsed(Duration d) {
    final mm = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final ss = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours.toString().padLeft(2, '0')}:$mm:$ss';
    }
    return '$mm:$ss';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowTick = useState(DateTime.now());
    final roomTick = ref.watch(liveKitRoomTickProvider);
    useListenable(roomTick);

    useEffect(() {
      final timer = Timer.periodic(const Duration(seconds: 1), (_) {
        nowTick.value = DateTime.now();
      });
      return timer.cancel;
    }, [state.callId]);

    final room = ref.read(callControllerProvider.notifier).activeRoom;
    lk.VideoTrack? remoteScreenTrack;
    lk.VideoTrack? remoteCameraTrack;
    if (room != null) {
      for (final p in room.remoteParticipants.values) {
        for (final pub in p.videoTrackPublications) {
          final track = pub.track;
          if (track == null || pub.muted) continue;
          if (pub.source == lk.TrackSource.screenShareVideo) {
            remoteScreenTrack ??= track;
          } else {
            remoteCameraTrack ??= track;
          }
        }
      }
    }
    lk.VideoTrack? localScreenTrack;
    lk.VideoTrack? localCameraTrack;
    if (room?.localParticipant != null) {
      for (final pub in room!.localParticipant!.videoTrackPublications) {
        final track = pub.track;
        if (track == null || pub.muted) continue;
        if (pub.source == lk.TrackSource.screenShareVideo) {
          localScreenTrack ??= track;
        } else {
          localCameraTrack ??= track;
        }
      }
    }

    final hasRemoteVideo =
        remoteScreenTrack != null || remoteCameraTrack != null;
    final lk.VideoTrack? mainTrack =
        remoteScreenTrack ?? remoteCameraTrack ?? localScreenTrack;
    final mainIsScreenShare =
        remoteScreenTrack != null ||
        (remoteCameraTrack == null && localScreenTrack != null);
    final isShowingOwnScreen =
        remoteScreenTrack == null &&
        remoteCameraTrack == null &&
        localScreenTrack != null;
    final lk.VideoTrack? pipTrack =
        localCameraTrack ?? (hasRemoteVideo ? localScreenTrack : null);
    final showVideoStage = expanded || hasRemoteVideo || localScreenTrack != null;

    final elapsed = nowTick.value.difference(state.connectedAt);

    return Positioned(
      right: 24,
      bottom: 24,
      child: Container(
        width: showVideoStage ? 640 : 400,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.railNavy,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x28000000),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    color: AppTheme.leafGreen,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'LiveKit LAN • ${state.participantCount} người • ${_formatElapsed(elapsed)}',
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.tabular(
                        const TextStyle(
                          color: AppTheme.onRailMuted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: expanded ? 'Thu gọn' : 'Mở rộng video',
                    onPressed: onToggleExpanded,
                    color: AppTheme.onRailMuted,
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    icon: Icon(
                      expanded
                          ? Icons.close_fullscreen_outlined
                          : Icons.open_in_full_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                state.peerName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (state.statusMessage != null &&
                  state.statusMessage!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  state.statusMessage!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: state.statusMessage!.startsWith('Không') ||
                            state.statusMessage!.startsWith('Lỗi')
                        ? const Color(0xFFFCA5A5)
                        : AppTheme.onRailMuted,
                    fontSize: 12,
                  ),
                ),
              ],
              if (showVideoStage) ...[
                const SizedBox(height: 12),
                Container(
                  height: 300,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A162B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (mainTrack != null)
                        lk.VideoTrackRenderer(
                          mainTrack,
                          fit: mainIsScreenShare
                              ? lk.VideoViewFit.contain
                              : lk.VideoViewFit.cover,
                        )
                      else
                        const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.videocam_outlined,
                                size: 32,
                                color: AppTheme.onRailMuted,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Chưa có luồng video từ đầu bên kia',
                                style: TextStyle(
                                  color: AppTheme.onRailMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (isShowingOwnScreen)
                        Positioned(
                          left: 12,
                          top: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.railNavy.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: const Text(
                              'Đang chia sẻ màn hình của bạn',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      if (pipTrack != null)
                        Positioned(
                          right: 12,
                          bottom: 12,
                          width: 144,
                          height: 100,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: lk.VideoTrackRenderer(pipTrack),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton.filledTonal(
                    tooltip: state.muted ? 'Bật micro' : 'Tắt micro',
                    onPressed: () =>
                        ref.read(callControllerProvider.notifier).toggleMute(),
                    icon: Icon(
                      state.muted
                          ? Icons.mic_off_outlined
                          : Icons.mic_outlined,
                      size: 18,
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: state.cameraOff ? 'Bật camera' : 'Tắt camera',
                    onPressed: () => ref
                        .read(callControllerProvider.notifier)
                        .toggleCamera(),
                    icon: Icon(
                      state.cameraOff
                          ? Icons.videocam_off_outlined
                          : Icons.videocam_outlined,
                      size: 18,
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: state.sharingScreen
                        ? 'Dừng chia sẻ màn hình'
                        : 'Chia sẻ màn hình',
                    style: state.sharingScreen
                        ? IconButton.styleFrom(
                            backgroundColor: AppTheme.primaryBlue,
                            foregroundColor: Colors.white,
                          )
                        : null,
                    onPressed: () async {
                      final notifier = ref.read(
                        callControllerProvider.notifier,
                      );
                      if (state.sharingScreen) {
                        await notifier.setScreenShare(enabled: false);
                        return;
                      }
                      String? sourceId;
                      if (!kIsWeb &&
                          (Platform.isWindows ||
                              Platform.isLinux ||
                              Platform.isMacOS)) {
                        final picked = await showScreenSharePickerDialog(
                          context,
                        );
                        if (picked == null) return;
                        sourceId = picked.id;
                      }
                      await notifier.setScreenShare(
                        enabled: true,
                        sourceId: sourceId,
                      );
                    },
                    icon: const Icon(Icons.screen_share_outlined, size: 18),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.crimsonUrgent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () =>
                        ref.read(callControllerProvider.notifier).endCall(),
                    icon: const Icon(Icons.call_end_outlined, size: 16),
                    label: const Text('Kết thúc'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
