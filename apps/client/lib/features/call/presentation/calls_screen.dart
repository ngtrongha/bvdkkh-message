import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hospital_brand_widgets.dart';
import '../../../domain/models/call_models.dart';
import '../../auth/providers/auth_providers.dart';
import '../providers/call_providers.dart';

class CallsScreen extends HookConsumerWidget {
  const CallsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final auth = ref.watch(authControllerProvider);
    final history = ref.watch(callHistoryProvider);

    useEffect(() {
      if (auth.isLiveServerMode) {
        Future.microtask(
          () => ref.read(callHistoryProvider.notifier).refreshFromServer(),
        );
      }
      return null;
    }, [auth.isLiveServerMode, auth.accessToken]);

    return ColoredBox(
      color: p.canvas,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HospitalPageHeader(
            title: 'Cuộc gọi nội bộ (LiveKit SFU LAN)',
            subtitle:
                'Âm thanh, video hội chẩn và chia sẻ màn hình truyền tải 100% trong mạng LAN qua coturn',
            trailing: auth.isLiveServerMode
                ? OutlinedButton.icon(
                    onPressed: () => ref
                        .read(callHistoryProvider.notifier)
                        .refreshFromServer(),
                    icon: const Icon(Icons.refresh_outlined, size: 16),
                    label: const Text('Làm mới'),
                  )
                : OutlinedButton.icon(
                    onPressed: () {
                      ref
                          .read(callControllerProvider.notifier)
                          .receiveIncomingCall(
                            callId:
                                'demo-in-${DateTime.now().millisecondsSinceEpoch}',
                            conversationId: 'conv-cc-team',
                            peerName: 'BS. Nguyễn Lan Anh (Cấp cứu)',
                            mediaType: CallMediaType.video,
                          );
                    },
                    icon: const Icon(Icons.ring_volume_outlined, size: 16),
                    label: const Text('Thử chuông cuộc gọi đến'),
                  ),
          ),
          const Divider(),
          Expanded(
            child: history.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.call_outlined,
                          size: 32,
                          color: p.inkMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Chưa có lịch sử cuộc gọi nội bộ',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: p.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Chọn đồng nghiệp trong Danh bạ hoặc phòng trò chuyện để bắt đầu cuộc gọi',
                          style: TextStyle(fontSize: 12, color: p.inkMuted),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(24),
                    itemCount: history.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final entry = history[index];
                      final isIncoming =
                          entry.direction == CallDirection.incoming;
                      final isVideo = entry.mediaType == CallMediaType.video;
                      return Card(
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        color: p.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: p.border),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: p.primarySoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              isIncoming
                                  ? Icons.call_received_outlined
                                  : Icons.call_made_outlined,
                              size: 18,
                              color: p.primary,
                            ),
                          ),
                          title: Text(
                            entry.peerName,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: p.inkPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '${isVideo ? "Video" : "Thoại"} • ${entry.outcome}',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.inkSecondary,
                            ),
                          ),
                          trailing: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.primarySoft,
                              foregroundColor: p.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              ref
                                  .read(callControllerProvider.notifier)
                                  .startCall(
                                    conversationId: entry.conversationId,
                                    peerName: entry.peerName,
                                    mediaType: entry.mediaType,
                                  );
                            },
                            icon: Icon(
                              isVideo
                                  ? Icons.videocam_outlined
                                  : Icons.call_outlined,
                              size: 16,
                            ),
                            label: const Text('Gọi lại'),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
