import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/models/call_models.dart';
import '../../call/providers/call_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../providers/updater_providers.dart';

class UpdateReadyBanner extends ConsumerWidget {
  const UpdateReadyBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(updaterControllerProvider);
    final release = update.availableRelease;
    if (update.stage != UpdateStage.readyToInstall ||
        update.bannerDismissed ||
        release == null) {
      return const SizedBox.shrink();
    }

    final p = context.palette;

    Future<void> confirmAndInstall() async {
      final callState = ref.read(callControllerProvider);
      final hasActiveCall = callState is! CallIdle;
      if (hasActiveCall) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Đang có cuộc gọi nội bộ'),
            content: Text(
              'Cài đặt phiên bản v${release.version} sẽ khởi động lại ứng dụng và kết thúc cuộc gọi hiện tại. Bạn có muốn tiếp tục?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Để sau'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.crimsonUrgent,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Cài đặt & khởi động lại'),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return;
      }

      final err = await ref
          .read(updaterControllerProvider.notifier)
          .installDownloadedUpdate();
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(err),
              backgroundColor: AppTheme.crimsonUrgent,
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    }

    void showReleaseDetails() {
      final sourceLabel = release.source == UpdateSource.lan
          ? 'Máy chủ LAN nội bộ'
          : 'GitHub Releases';
      final shaShort = (update.verifiedSha256 ?? '').isEmpty
          ? 'Chưa có'
          : '${update.verifiedSha256!.substring(0, 16)}...';
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Bản cập nhật BVDKKH-Message v${release.version}'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nguồn: $sourceLabel',
                    style: TextStyle(fontSize: 12, color: p.inkSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gói cài đặt: ${update.selectedArtifact?.filename ?? ""}',
                    style: AppTheme.tabular(
                      TextStyle(fontSize: 12, color: p.inkSecondary),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'SHA-256 đã xác minh: $shaShort',
                    style: AppTheme.tabular(
                      TextStyle(fontSize: 12, color: p.leafGreenInk),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 12),
                  Text(
                    release.releaseNotes.trim().isEmpty
                        ? 'Cải thiện hiệu năng và độ ổn định ứng dụng.'
                        : release.releaseNotes.trim(),
                    style: TextStyle(
                      fontSize: 13,
                      color: p.inkPrimary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Đóng'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                confirmAndInstall();
              },
              icon: const Icon(Icons.restart_alt_rounded, size: 16),
              label: const Text('Cài đặt & khởi động lại'),
            ),
          ],
        ),
      );
    }

    return Material(
      key: const Key('update_ready_banner'),
      color: p.primarySoft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.border)),
        ),
        child: Row(
          children: [
            Icon(Icons.system_update_alt_outlined, size: 18, color: p.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Đã tải xong phiên bản v${release.version} (đã xác minh SHA-256).',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: p.inkPrimary,
                ),
              ),
            ),
            TextButton(
              onPressed: showReleaseDetails,
              child: const Text('Chi tiết'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              key: const Key('install_update_banner_button'),
              onPressed: confirmAndInstall,
              icon: const Icon(Icons.restart_alt_rounded, size: 16),
              label: const Text('Cài đặt & khởi động lại'),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Ẩn thông báo này',
              onPressed: () =>
                  ref.read(updaterControllerProvider.notifier).dismissBanner(),
              icon: Icon(Icons.close, size: 18, color: p.inkSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
