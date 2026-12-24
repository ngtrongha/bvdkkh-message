import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hospital_brand_widgets.dart';
import '../../../data/remote/hospital_api_client.dart';
import '../../../domain/models/conversation.dart';
import '../../../domain/models/message.dart';
import '../../../domain/models/message_media_codec.dart';
import '../../../domain/models/staff_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../providers/chat_providers.dart';
import '../providers/media_providers.dart';
import 'chat_media_widgets.dart';
import 'create_conversation_dialog.dart';

enum _PanelView { main, storage, members, urgent }

final class _SharedImageItem {
  const _SharedImageItem({
    required this.messageId,
    required this.body,
    required this.createdAt,
  });

  final String messageId;
  final ImageMessageBody body;
  final DateTime createdAt;
}

final class _SharedFileItem {
  const _SharedFileItem({
    required this.messageId,
    required this.body,
    required this.createdAt,
  });

  final String messageId;
  final FileMessageBody body;
  final DateTime createdAt;
}

final class _SharedLinkItem {
  const _SharedLinkItem({
    required this.messageId,
    required this.url,
    required this.host,
    required this.senderName,
    required this.createdAt,
  });

  final String messageId;
  final String url;
  final String host;
  final String senderName;
  final DateTime createdAt;
}

final RegExp _urlRegex = RegExp(r'https?://[^\s<>"]+', caseSensitive: false);

String _cleanExtractedUrl(String raw) {
  var s = raw.trim();
  while (s.isNotEmpty && '),.;]!'.contains(s[s.length - 1])) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

String _formatShortDate(DateTime dt) {
  final local = dt.toLocal();
  final now = DateTime.now();
  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    return 'Hôm nay';
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (local.year == yesterday.year &&
      local.month == yesterday.month &&
      local.day == yesterday.day) {
    return 'Hôm qua';
  }
  final dd = local.day.toString().padLeft(2, '0');
  final mm = local.month.toString().padLeft(2, '0');
  return '$dd/$mm/${local.year}';
}

({String label, Color bg, Color fg}) _fileBadgeStyle(
  String fileName,
  HospitalPalette p,
) {
  final dot = fileName.lastIndexOf('.');
  final ext = dot >= 0 ? fileName.substring(dot + 1).toLowerCase() : '';
  return switch (ext) {
    'pdf' => (label: 'PDF', bg: p.crimsonDot, fg: Colors.white),
    'doc' || 'docx' => (label: 'W', bg: AppTheme.primaryBlue, fg: Colors.white),
    'xls' || 'xlsx' || 'csv' => (
      label: 'XLS',
      bg: p.leafGreenDot,
      fg: Colors.white,
    ),
    'ppt' || 'pptx' => (label: 'PPT', bg: p.amberDot, fg: Colors.white),
    'md' || 'txt' => (
      label: ext.toUpperCase(),
      bg: AppTheme.primaryBlueHover,
      fg: Colors.white,
    ),
    'zip' || 'rar' || '7z' => (label: 'ZIP', bg: p.amberInk, fg: Colors.white),
    'dcm' => (label: 'DCM', bg: AppTheme.railNavy, fg: Colors.white),
    _ => (
      label: ext.isEmpty
          ? 'FILE'
          : (ext.length > 4 ? ext.substring(0, 4) : ext).toUpperCase(),
      bg: p.inkSecondary,
      fg: Colors.white,
    ),
  };
}

class ConversationInfoPanel extends HookConsumerWidget {
  const ConversationInfoPanel({
    super.key,
    required this.conversation,
    required this.enterToSend,
    required this.staffList,
    required this.onNotify,
    required this.onFocusSearch,
    required this.onCreateGroupWithPeer,
    this.width = 320,
  });

  final Conversation conversation;
  final bool enterToSend;
  final List<StaffUser> staffList;
  final void Function(String message, {bool isError}) onNotify;
  final VoidCallback onFocusSearch;
  final Future<void> Function(String? peerUserId) onCreateGroupWithPeer;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final auth = ref.watch(authControllerProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final mutedIds = ref.watch(mutedConversationsProvider);
    final isMuted = mutedIds.contains(conversation.id);
    final isGroupLike = conversation.type != ConversationType.direct;

    final messages =
        ref.watch(messagesProvider(conversation.id)).value ??
        const <ChatMessage>[];

    final view = useState(_PanelView.main);
    final storageTab = useState(0); // 0: Ảnh/Video, 1: File, 2: Link
    final mediaExpanded = useState(true);
    final filesExpanded = useState(true);
    final linksExpanded = useState(true);
    final membersExpanded = useState(true);
    final boardExpanded = useState(true);
    final securityExpanded = useState(true);

    final storageFilterCtrl = useTextEditingController();
    final memberFilterCtrl = useTextEditingController();
    useListenable(storageFilterCtrl);
    useListenable(memberFilterCtrl);

    final membersState = useState<List<ConversationMemberInfo>>(const []);
    final loadingMembers = useState(false);

    Future<void> loadMembers() async {
      if (!isGroupLike || !auth.isLiveServerMode || auth.accessToken == null) {
        membersState.value = const [];
        return;
      }
      loadingMembers.value = true;
      try {
        final list = await ref
            .read(hospitalApiClientProvider)
            .fetchConversationMembers(
              baseUrl: prefs.lanServerUrl,
              accessToken: auth.accessToken!,
              conversationId: conversation.id,
            );
        if (context.mounted) membersState.value = list;
      } catch (_) {
        if (context.mounted) membersState.value = const [];
      } finally {
        if (context.mounted) loadingMembers.value = false;
      }
    }

    useEffect(() {
      view.value = _PanelView.main;
      storageFilterCtrl.clear();
      memberFilterCtrl.clear();
      unawaited(loadMembers());
      return null;
    }, [conversation.id, auth.isLiveServerMode, auth.accessToken]);

    final peer = !isGroupLike && conversation.peerUserId != null
        ? staffList
              .where((s) => s.id == conversation.peerUserId)
              .firstOrNull
        : null;

    // Extract media / files / links / urgent messages (newest first)
    final sharedImages = <_SharedImageItem>[];
    final sharedFiles = <_SharedFileItem>[];
    final sharedLinks = <_SharedLinkItem>[];
    final urgentMessages = <ChatMessage>[];
    final seenLinks = <String>{};

    for (final msg in messages.reversed) {
      if (msg.body is RecalledMessageBody) continue;
      if (msg.isUrgent || msg.body is UrgentAlertMessageBody) {
        urgentMessages.add(msg);
      }
      switch (msg.body) {
        case final ImageMessageBody img:
          sharedImages.add(
            _SharedImageItem(
              messageId: msg.id,
              body: img,
              createdAt: msg.createdAt,
            ),
          );
        case final FileMessageBody file:
          sharedFiles.add(
            _SharedFileItem(
              messageId: msg.id,
              body: file,
              createdAt: msg.createdAt,
            ),
          );
        case TextMessageBody(:final text):
          for (final match in _urlRegex.allMatches(text)) {
            final clean = _cleanExtractedUrl(match.group(0) ?? '');
            if (clean.isEmpty || !seenLinks.add(clean)) continue;
            final host = Uri.tryParse(clean)?.host ?? clean;
            sharedLinks.add(
              _SharedLinkItem(
                messageId: msg.id,
                url: clean,
                host: host.isEmpty ? clean : host,
                senderName: msg.senderName,
                createdAt: msg.createdAt,
              ),
            );
          }
        case UrgentAlertMessageBody(:final text):
          for (final match in _urlRegex.allMatches(text)) {
            final clean = _cleanExtractedUrl(match.group(0) ?? '');
            if (clean.isEmpty || !seenLinks.add(clean)) continue;
            final host = Uri.tryParse(clean)?.host ?? clean;
            sharedLinks.add(
              _SharedLinkItem(
                messageId: msg.id,
                url: clean,
                host: host.isEmpty ? clean : host,
                senderName: msg.senderName,
                createdAt: msg.createdAt,
              ),
            );
          }
        case VoiceMessageBody() || RecalledMessageBody():
          break;
      }
    }

    final myMember = membersState.value
        .where((m) => m.userId == auth.user?.id)
        .firstOrNull;
    final canRemoveOthers =
        auth.user?.role == UserRole.admin || myMember?.memberRole == 'owner';

    final typeLabel = switch (conversation.type) {
      ConversationType.department => 'Nhóm Khoa / Phòng',
      ConversationType.group => 'Nhóm hội chẩn',
      ConversationType.secretE2ee => 'Chat bí mật E2EE',
      ConversationType.direct => peer?.title.isNotEmpty == true
          ? peer!.title
          : 'Trao đổi cá nhân',
    };

    Future<void> toggleMute() async {
      final nowMuted = await ref
          .read(mutedConversationsProvider.notifier)
          .toggle(conversation.id);
      onNotify(
        nowMuted
            ? 'Đã tắt thông báo hội thoại này.'
            : 'Đã bật lại thông báo hội thoại này.',
      );
    }

    Future<void> togglePin() async {
      await ref
          .read(chatRepositoryProvider)
          .setConversationPinned(conversation.id, !conversation.pinned);
      onNotify(
        !conversation.pinned
            ? 'Đã ghim hội thoại.'
            : 'Đã bỏ ghim hội thoại.',
      );
    }

    Future<void> handleAddMembers() async {
      if (!auth.isLiveServerMode || auth.accessToken == null) {
        onNotify('Kết nối máy chủ LAN để thêm thành viên nhóm.');
        return;
      }
      final excluded = <String>{
        if (auth.user != null) auth.user!.id,
        ...membersState.value.map((m) => m.userId),
      };
      final picked = await showAddMembersDialog(
        context: context,
        staff: staffList,
        excludedUserIds: excluded,
      );
      if (picked == null || picked.isEmpty || !context.mounted) return;
      try {
        final updated = await ref
            .read(hospitalApiClientProvider)
            .addConversationMembers(
              baseUrl: prefs.lanServerUrl,
              accessToken: auth.accessToken!,
              conversationId: conversation.id,
              memberIds: picked,
            );
        if (context.mounted) membersState.value = updated;
        onNotify('Đã thêm ${picked.length} thành viên.');
      } on HospitalApiException catch (err) {
        onNotify(err.message, isError: true);
      }
    }

    Future<void> handleLeaveGroup() async {
      if (!auth.isLiveServerMode || auth.user == null || auth.accessToken == null) {
        return;
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Rời khỏi nhóm?'),
          content: Text(
            'Bạn sẽ không còn nhận tin nhắn từ "${conversation.title}" cho đến khi được thêm lại.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.crimsonUrgent,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Rời khỏi nhóm'),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      try {
        await ref
            .read(hospitalApiClientProvider)
            .removeConversationMember(
              baseUrl: prefs.lanServerUrl,
              accessToken: auth.accessToken!,
              conversationId: conversation.id,
              userId: auth.user!.id,
            );
        await ref
            .read(chatRepositoryProvider)
            .deleteLocalConversation(conversation.id);
        ref.read(selectedConversationIdProvider.notifier).select('');
        onNotify('Đã rời khỏi nhóm.');
      } on HospitalApiException catch (err) {
        onNotify(err.message, isError: true);
      }
    }

    Future<void> openStorage(int tabIndex) async {
      storageTab.value = tabIndex;
      storageFilterCtrl.clear();
      view.value = _PanelView.storage;
    }

    Future<void> downloadFile(_SharedFileItem item) async {
      final saved = await ref
          .read(mediaCacheProvider.notifier)
          .saveAttachmentToDisk(
            suggestedName: item.body.fileName,
            attachmentId: item.body.attachmentId,
            localPath: item.body.localPath,
          );
      if (!context.mounted) return;
      onNotify(
        saved != null
            ? 'Đã lưu tệp: $saved'
            : 'Không thể tải xuống tệp đính kèm.',
        isError: saved == null,
      );
    }

    void copyLink(String url) {
      Clipboard.setData(ClipboardData(text: url));
      onNotify('Đã sao chép liên kết.');
    }

    Widget buildHeader({required String title, VoidCallback? onBack}) {
      return Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(bottom: BorderSide(color: p.border)),
        ),
        child: Row(
          children: [
            if (onBack != null)
              IconButton(
                tooltip: 'Quay lại',
                onPressed: onBack,
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 16,
                  color: p.inkPrimary,
                ),
              )
            else
              const SizedBox(width: 40),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: p.inkPrimary,
                ),
              ),
            ),
            const SizedBox(width: 40),
          ],
        ),
      );
    }

    Widget buildSectionCard({
      required String title,
      required bool expanded,
      required VoidCallback onToggle,
      required Widget child,
    }) {
      return Container(
        color: p.surface,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: p.inkPrimary,
                        ),
                      ),
                    ),
                    Icon(
                      expanded
                          ? Icons.arrow_drop_down_rounded
                          : Icons.arrow_right_rounded,
                      size: 22,
                      color: p.inkSecondary,
                    ),
                  ],
                ),
              ),
            ),
            if (expanded) ...[
              const SizedBox(height: 10),
              child,
            ],
          ],
        ),
      );
    }

    Widget buildViewAllButton({
      required Key key,
      required VoidCallback onPressed,
    }) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: SizedBox(
          width: double.infinity,
          height: 34,
          child: TextButton(
            key: key,
            onPressed: onPressed,
            style: TextButton.styleFrom(
              backgroundColor: p.surfaceSubtle,
              foregroundColor: p.inkPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            child: const Text(
              'Xem tất cả',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      );
    }

    Widget buildFileRow(_SharedFileItem item) {
      final badge = _fileBadgeStyle(item.body.fileName, p);
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => downloadFile(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: badge.bg,
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: Text(
                  badge.label,
                  style: TextStyle(
                    color: badge.fg,
                    fontSize: badge.label.length >= 4 ? 10 : 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.body.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: p.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            MessageMediaCodec.formatBytes(item.body.sizeBytes),
                            style: AppTheme.tabular(
                              TextStyle(fontSize: 11, color: p.inkMuted),
                            ),
                          ),
                        ),
                        Text(
                          _formatShortDate(item.createdAt),
                          style: AppTheme.tabular(
                            TextStyle(fontSize: 11, color: p.inkMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget buildLinkRow(_SharedLinkItem item) {
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => copyLink(item.url),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: p.border),
                ),
                child: Icon(Icons.link_rounded, size: 20, color: p.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.host,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: p.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: p.primary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _formatShortDate(item.createdAt),
                style: AppTheme.tabular(
                  TextStyle(fontSize: 10.5, color: p.inkMuted),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget buildHeroAvatar() {
      if (!isGroupLike) {
        return StaffAvatarWidget(
          userId: peer?.id ?? conversation.peerUserId ?? conversation.id,
          fullName: peer?.fullName ?? conversation.title,
          avatarVersion: peer?.avatarVersion ?? 0,
          size: 56,
          presence: peer?.presence,
          borderRadius: 28,
        );
      }

      final members = membersState.value;
      if (members.length >= 2) {
        final top = members.take(3).toList();
        return SizedBox(
          width: 56,
          height: 56,
          child: Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              for (final m in top)
                StaffAvatarWidget(
                  userId: m.userId,
                  fullName: m.fullName,
                  avatarVersion: m.avatarVersion,
                  size: 27,
                  borderRadius: 14,
                ),
              Container(
                width: 27,
                height: 27,
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.border),
                ),
                alignment: Alignment.center,
                child: Text(
                  members.length > 99 ? '99+' : '${members.length}',
                  style: AppTheme.tabular(
                    TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: p.inkPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: p.primarySoft,
          shape: BoxShape.circle,
          border: Border.all(color: p.border),
        ),
        child: Icon(
          conversation.type == ConversationType.department
              ? Icons.apartment_rounded
              : (conversation.type == ConversationType.secretE2ee
                    ? Icons.lock_outline_rounded
                    : Icons.groups_rounded),
          size: 26,
          color: p.primary,
        ),
      );
    }

    Widget buildMainView() {
      return Column(
        children: [
          buildHeader(
            title: isGroupLike ? 'Thông tin nhóm' : 'Thông tin hội thoại',
          ),
          Expanded(
            child: ColoredBox(
              color: p.canvas,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  // Hero Profile & Quick Actions Card
                  Container(
                    color: p.surface,
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                    child: Column(
                      children: [
                        buildHeroAvatar(),
                        const SizedBox(height: 12),
                        Text(
                          conversation.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: p.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          typeLabel,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.inkSecondary),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _QuickCircleAction(
                              key: const Key('info_panel_mute_btn'),
                              icon: isMuted
                                  ? Icons.notifications_off_outlined
                                  : Icons.notifications_none_rounded,
                              label: isMuted
                                  ? 'Bật thông báo'
                                  : 'Tắt thông báo',
                              active: isMuted,
                              onTap: toggleMute,
                            ),
                            _QuickCircleAction(
                              key: const Key('info_panel_pin_btn'),
                              icon: conversation.pinned
                                  ? Icons.push_pin_rounded
                                  : Icons.push_pin_outlined,
                              label: conversation.pinned
                                  ? 'Bỏ ghim hội thoại'
                                  : 'Ghim hội thoại',
                              active: conversation.pinned,
                              onTap: togglePin,
                            ),
                            if (!isGroupLike)
                              _QuickCircleAction(
                                key: const Key('info_panel_create_group_btn'),
                                icon: Icons.group_add_outlined,
                                label: 'Tạo nhóm trò chuyện',
                                onTap: () => onCreateGroupWithPeer(
                                  conversation.peerUserId,
                                ),
                              )
                            else ...[
                              _QuickCircleAction(
                                key: const Key('drawer_add_members_btn'),
                                icon: Icons.person_add_outlined,
                                label: 'Thêm thành viên',
                                onTap: handleAddMembers,
                              ),
                              _QuickCircleAction(
                                key: const Key('info_panel_search_btn'),
                                icon: Icons.search_rounded,
                                label: 'Tìm tin nhắn',
                                onTap: onFocusSearch,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (isGroupLike) ...[
                    const SizedBox(height: 8),
                    buildSectionCard(
                      title: 'Thành viên nhóm',
                      expanded: membersExpanded.value,
                      onToggle: () =>
                          membersExpanded.value = !membersExpanded.value,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => view.value = _PanelView.members,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.groups_outlined,
                                size: 20,
                                color: p.inkSecondary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  auth.isLiveServerMode
                                      ? (loadingMembers.value
                                            ? 'Đang tải thành viên...'
                                            : '${membersState.value.length} thành viên')
                                      : 'Xem thành viên phòng',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: p.inkPrimary,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: p.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    buildSectionCard(
                      title: 'Bảng tin nhóm',
                      expanded: boardExpanded.value,
                      onToggle: () =>
                          boardExpanded.value = !boardExpanded.value,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => view.value = _PanelView.urgent,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.notification_important_outlined,
                                size: 20,
                                color: urgentMessages.isNotEmpty
                                    ? p.crimsonInk
                                    : p.inkSecondary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Tin nhắn khẩn (${urgentMessages.length})',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: p.inkPrimary,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: p.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),

                  // Ảnh/Video Card
                  buildSectionCard(
                    title: 'Ảnh/Video',
                    expanded: mediaExpanded.value,
                    onToggle: () => mediaExpanded.value = !mediaExpanded.value,
                    child: sharedImages.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Chưa có hình ảnh nào được chia sẻ trong hội thoại này.',
                              style: TextStyle(fontSize: 12, color: p.inkMuted),
                            ),
                          )
                        : Column(
                            children: [
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: sharedImages.length > 8
                                    ? 8
                                    : sharedImages.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 4,
                                      crossAxisSpacing: 6,
                                      mainAxisSpacing: 6,
                                    ),
                                itemBuilder: (_, idx) =>
                                    _SharedImageThumbTile(
                                      item: sharedImages[idx],
                                    ),
                              ),
                              buildViewAllButton(
                                key: const Key('info_panel_view_all_media_btn'),
                                onPressed: () => openStorage(0),
                              ),
                            ],
                          ),
                  ),

                  const SizedBox(height: 8),

                  // File Card
                  buildSectionCard(
                    title: 'File',
                    expanded: filesExpanded.value,
                    onToggle: () => filesExpanded.value = !filesExpanded.value,
                    child: sharedFiles.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Chưa có tệp nào được chia sẻ trong hội thoại này.',
                              style: TextStyle(fontSize: 12, color: p.inkMuted),
                            ),
                          )
                        : Column(
                            children: [
                              for (final item in sharedFiles.take(3))
                                buildFileRow(item),
                              buildViewAllButton(
                                key: const Key('info_panel_view_all_files_btn'),
                                onPressed: () => openStorage(1),
                              ),
                            ],
                          ),
                  ),

                  const SizedBox(height: 8),

                  // Link Card
                  buildSectionCard(
                    title: 'Link',
                    expanded: linksExpanded.value,
                    onToggle: () => linksExpanded.value = !linksExpanded.value,
                    child: sharedLinks.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Chưa có liên kết nào được chia sẻ trong hội thoại này.',
                              style: TextStyle(fontSize: 12, color: p.inkMuted),
                            ),
                          )
                        : Column(
                            children: [
                              for (final item in sharedLinks.take(3))
                                buildLinkRow(item),
                              buildViewAllButton(
                                key: const Key('info_panel_view_all_links_btn'),
                                onPressed: () => openStorage(2),
                              ),
                            ],
                          ),
                  ),

                  const SizedBox(height: 8),

                  // Security & Shortcuts Card
                  buildSectionCard(
                    title: 'Thiết lập bảo mật',
                    expanded: securityExpanded.value,
                    onToggle: () =>
                        securityExpanded.value = !securityExpanded.value,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: p.leafGreenSoft,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: p.leafGreenBorder),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.verified_user_outlined,
                                size: 16,
                                color: p.leafGreenInk,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  conversation.isE2ee
                                      ? 'Mã hóa đầu cuối E2EE trên thiết bị đầu cuối'
                                      : 'Mã hóa Envelope AES-256-GCM & TLS 1.3 nội bộ',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: p.inkPrimary,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        const _InfoShortcutRow(
                          label: 'Tìm tin nhắn',
                          shortcut: 'Ctrl+K',
                        ),
                        const SizedBox(height: 6),
                        const _InfoShortcutRow(
                          label: 'Cài đặt ứng dụng',
                          shortcut: 'Ctrl+,',
                        ),
                        const SizedBox(height: 6),
                        const _InfoShortcutRow(
                          label: 'Khóa nhanh màn hình',
                          shortcut: 'Ctrl+L',
                        ),
                        const SizedBox(height: 6),
                        _InfoShortcutRow(
                          label: 'Gửi tin nhắn',
                          shortcut: enterToSend ? 'Enter' : 'Ctrl+Enter',
                        ),
                        if (isGroupLike &&
                            auth.isLiveServerMode &&
                            auth.user != null) ...[
                          const SizedBox(height: 14),
                          const Divider(),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: p.crimsonInk,
                              backgroundColor: p.crimsonSoft,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: handleLeaveGroup,
                            icon: const Icon(
                              Icons.exit_to_app_outlined,
                              size: 16,
                            ),
                            label: const Text('Rời khỏi nhóm'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      );
    }

    Widget buildStorageView() {
      final q = storageFilterCtrl.text.trim().toLowerCase();
      final filteredImages = q.isEmpty
          ? sharedImages
          : sharedImages
                .where((e) => e.body.fileName.toLowerCase().contains(q))
                .toList();
      final filteredFiles = q.isEmpty
          ? sharedFiles
          : sharedFiles
                .where((e) => e.body.fileName.toLowerCase().contains(q))
                .toList();
      final filteredLinks = q.isEmpty
          ? sharedLinks
          : sharedLinks
                .where(
                  (e) =>
                      e.url.toLowerCase().contains(q) ||
                      e.host.toLowerCase().contains(q),
                )
                .toList();

      return Column(
        children: [
          buildHeader(
            title: 'Kho lưu trữ',
            onBack: () => view.value = _PanelView.main,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final entry in const [
                      (0, 'Ảnh/Video'),
                      (1, 'File'),
                      (2, 'Link'),
                    ])
                      Expanded(
                        child: InkWell(
                          onTap: () => storageTab.value = entry.$1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  width: 2,
                                  color: storageTab.value == entry.$1
                                      ? p.primary
                                      : p.border,
                                ),
                              ),
                            ),
                            child: Text(
                              entry.$2,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: storageTab.value == entry.$1
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: storageTab.value == entry.$1
                                    ? p.primary
                                    : p.inkSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: storageFilterCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Lọc theo tên tệp hoặc đường dẫn...',
                    prefixIcon: Icon(Icons.search, size: 17),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (storageTab.value) {
              0 =>
                filteredImages.isEmpty
                    ? Center(
                        child: Text(
                          'Không có hình ảnh phù hợp.',
                          style: TextStyle(fontSize: 12.5, color: p.inkMuted),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: filteredImages.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 6,
                              mainAxisSpacing: 6,
                            ),
                        itemBuilder: (_, idx) =>
                            _SharedImageThumbTile(item: filteredImages[idx]),
                      ),
              1 =>
                filteredFiles.isEmpty
                    ? Center(
                        child: Text(
                          'Không có tệp phù hợp.',
                          style: TextStyle(fontSize: 12.5, color: p.inkMuted),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: filteredFiles.length,
                        separatorBuilder: (_, _) => const Divider(height: 8),
                        itemBuilder: (_, idx) =>
                            buildFileRow(filteredFiles[idx]),
                      ),
              _ =>
                filteredLinks.isEmpty
                    ? Center(
                        child: Text(
                          'Không có liên kết phù hợp.',
                          style: TextStyle(fontSize: 12.5, color: p.inkMuted),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: filteredLinks.length,
                        separatorBuilder: (_, _) => const Divider(height: 8),
                        itemBuilder: (_, idx) =>
                            buildLinkRow(filteredLinks[idx]),
                      ),
            },
          ),
        ],
      );
    }

    Widget buildMembersView() {
      final q = memberFilterCtrl.text.trim().toLowerCase();
      final filteredMembers = q.isEmpty
          ? membersState.value
          : membersState.value
                .where(
                  (m) =>
                      m.fullName.toLowerCase().contains(q) ||
                      m.employeeCode.toLowerCase().contains(q),
                )
                .toList();

      return Column(
        children: [
          buildHeader(
            title: auth.isLiveServerMode
                ? 'Thành viên (${membersState.value.length})'
                : 'Thành viên nhóm',
            onBack: () => view.value = _PanelView.main,
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (auth.isLiveServerMode && auth.accessToken != null) ...[
                  FilledButton.tonalIcon(
                    onPressed: handleAddMembers,
                    icon: const Icon(Icons.person_add_outlined, size: 16),
                    label: const Text('Thêm thành viên'),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: memberFilterCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Tìm thành viên...',
                    prefixIcon: Icon(Icons.search, size: 17),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: !auth.isLiveServerMode
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Kết nối máy chủ LAN để xem và quản lý thành viên nhóm.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: p.inkMuted),
                      ),
                    ),
                  )
                : loadingMembers.value
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    itemCount: filteredMembers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, idx) {
                      final member = filteredMembers[idx];
                      return Row(
                        children: [
                          StaffAvatarWidget(
                            userId: member.userId,
                            fullName: member.fullName,
                            avatarVersion: member.avatarVersion,
                            size: 36,
                            presence: member.presence,
                            borderRadius: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  member.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: p.inkPrimary,
                                  ),
                                ),
                                Text(
                                  member.memberRole == 'owner'
                                      ? 'Trưởng nhóm • ${member.employeeCode}'
                                      : (member.title.isNotEmpty
                                            ? member.title
                                            : member.employeeCode),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: member.memberRole == 'owner'
                                        ? p.primary
                                        : p.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (canRemoveOthers && member.userId != auth.user?.id)
                            IconButton(
                              tooltip: 'Xóa khỏi nhóm',
                              iconSize: 18,
                              onPressed: () async {
                                try {
                                  final updated = await ref
                                      .read(hospitalApiClientProvider)
                                      .removeConversationMember(
                                        baseUrl: prefs.lanServerUrl,
                                        accessToken: auth.accessToken!,
                                        conversationId: conversation.id,
                                        userId: member.userId,
                                      );
                                  if (context.mounted) {
                                    membersState.value = updated;
                                  }
                                  onNotify(
                                    'Đã xóa ${member.fullName} khỏi nhóm.',
                                  );
                                } on HospitalApiException catch (err) {
                                  onNotify(err.message, isError: true);
                                }
                              },
                              icon: Icon(
                                Icons.person_remove_outlined,
                                color: p.crimsonInk,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      );
    }

    Widget buildUrgentView() {
      return Column(
        children: [
          buildHeader(
            title: 'Tin nhắn khẩn',
            onBack: () => view.value = _PanelView.main,
          ),
          Expanded(
            child: urgentMessages.isEmpty
                ? Center(
                    child: Text(
                      'Chưa có thông báo khẩn nào trong nhóm.',
                      style: TextStyle(fontSize: 12.5, color: p.inkMuted),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: urgentMessages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final msg = urgentMessages[idx];
                      final text = switch (msg.body) {
                        UrgentAlertMessageBody(:final text) => text,
                        TextMessageBody(:final text) => text,
                        _ => MessageMediaCodec.previewTextForBody(
                          msg.body,
                          isUrgent: msg.isUrgent,
                        ),
                      };
                      return Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: p.crimsonSoft,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.crimsonBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    msg.senderName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: p.crimsonInk,
                                    ),
                                  ),
                                ),
                                Text(
                                  _formatShortDate(msg.createdAt),
                                  style: AppTheme.tabular(
                                    TextStyle(
                                      fontSize: 10.5,
                                      color: p.inkMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              text,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: p.inkPrimary,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    }

    return SizedBox(
      width: width,
      child: ColoredBox(
        color: p.surface,
        child: switch (view.value) {
          _PanelView.main => buildMainView(),
          _PanelView.storage => buildStorageView(),
          _PanelView.members => buildMembersView(),
          _PanelView.urgent => buildUrgentView(),
        },
      ),
    );
  }
}

class _QuickCircleAction extends StatelessWidget {
  const _QuickCircleAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: 66,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: active ? p.primarySoft : p.surfaceSubtle,
                  shape: BoxShape.circle,
                  border: active ? Border.all(color: p.primary) : null,
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: active ? p.primary : p.inkPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  color: active ? p.primary : p.inkSecondary,
                  fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SharedImageThumbTile extends HookConsumerWidget {
  const _SharedImageThumbTile({required this.item});

  final _SharedImageItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final body = item.body;
    final mediaCache = ref.watch(mediaCacheProvider);
    final localBytes = useState<Uint8List?>(null);

    useEffect(() {
      var active = true;
      final path = body.localPath;
      if (path != null) {
        final f = File(path);
        if (f.existsSync()) {
          f.readAsBytes().then((b) {
            if (active) localBytes.value = b;
          });
          return () => active = false;
        }
      }
      if (body.attachmentId != null &&
          !mediaCache.containsKey(body.attachmentId)) {
        Future.microtask(
          () => ref
              .read(mediaCacheProvider.notifier)
              .ensureLoaded(body.attachmentId!),
        );
      }
      return () => active = false;
    }, [body.localPath, body.attachmentId]);

    final bytes =
        localBytes.value ??
        (body.attachmentId != null ? mediaCache[body.attachmentId!] : null);

    return GestureDetector(
      onTap: bytes == null
          ? null
          : () => showChatImagePreviewDialog(
              context: context,
              ref: ref,
              bytes: bytes,
              fileName: body.fileName,
              attachmentId: body.attachmentId,
              localPath: body.localPath,
            ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Container(
          decoration: BoxDecoration(
            color: p.surfaceSubtle,
            border: Border.all(color: p.border),
            borderRadius: BorderRadius.circular(6),
          ),
          child: bytes != null
              ? Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                )
              : Icon(Icons.image_outlined, size: 18, color: p.inkMuted),
        ),
      ),
    );
  }
}

class _InfoShortcutRow extends StatelessWidget {
  const _InfoShortcutRow({required this.label, required this.shortcut});

  final String label;
  final String shortcut;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: p.inkSecondary),
          ),
        ),
        KeycapBadge(shortcut),
      ],
    );
  }
}
