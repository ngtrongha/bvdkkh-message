part of '../chat_shell_screen.dart';

class _ConversationHeader extends ConsumerWidget {
  const _ConversationHeader({
    required this.conversation,
    this.peer,
    required this.drawerOpen,
    required this.onToggleDrawer,
  });

  final Conversation conversation;
  final StaffUser? peer;
  final bool drawerOpen;
  final VoidCallback onToggleDrawer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Container(
      height: 64,
      color: p.surface,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          if (peer != null) ...[
            StaffAvatarWidget(
              userId: peer!.id,
              fullName: peer!.fullName,
              avatarVersion: peer!.avatarVersion,
              size: 36,
              presence: peer!.presence,
              dotBorderColor: p.surface,
              borderRadius: 8,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conversation.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: p.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                if (peer != null)
                  Row(
                    children: [
                      ShiftPresenceBadge(peer!.presence),
                      const SizedBox(width: 12),
                      Icon(
                        conversation.isE2ee
                            ? Icons.enhanced_encryption_outlined
                            : Icons.shield_outlined,
                        size: 14,
                        color: p.leafGreenDot,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          conversation.isE2ee ? 'E2EE' : 'AES-256-GCM',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Icon(
                        conversation.isE2ee
                            ? Icons.enhanced_encryption_outlined
                            : Icons.shield_outlined,
                        size: 14,
                        color: p.leafGreenDot,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          conversation.isE2ee
                              ? 'Mã hóa đầu cuối E2EE (Phòng bí mật)'
                              : 'TLS 1.3 nội bộ • AES-256-GCM',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Gọi thoại (LiveKit LAN)',
            onPressed: () => ref
                .read(callControllerProvider.notifier)
                .startCall(
                  conversationId: conversation.id,
                  peerName: conversation.title,
                  mediaType: CallMediaType.audio,
                  isGroup: conversation.type != ConversationType.direct,
                ),
            icon: Icon(Icons.call_outlined, size: 18, color: p.inkSecondary),
          ),
          IconButton(
            tooltip: 'Gọi video / Hội chẩn',
            onPressed: () => ref
                .read(callControllerProvider.notifier)
                .startCall(
                  conversationId: conversation.id,
                  peerName: conversation.title,
                  mediaType: CallMediaType.video,
                  isGroup: conversation.type != ConversationType.direct,
                ),
            icon: Icon(Icons.videocam_outlined, size: 18, color: p.inkSecondary),
          ),
          IconButton(
            tooltip: 'Chia sẻ màn hình',
            onPressed: () {
              ref
                  .read(callControllerProvider.notifier)
                  .startCall(
                    conversationId: conversation.id,
                    peerName: conversation.title,
                    mediaType: CallMediaType.video,
                    isGroup: conversation.type != ConversationType.direct,
                  );
              ref.read(callControllerProvider.notifier).toggleScreenShare();
            },
            icon: Icon(
              Icons.screen_share_outlined,
              size: 18,
              color: p.inkSecondary,
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Thông tin phòng',
            onPressed: onToggleDrawer,
            style: drawerOpen
                ? IconButton.styleFrom(
                    backgroundColor: p.primarySoft,
                    foregroundColor: p.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  )
                : null,
            icon: Icon(
              Icons.info_outlined,
              size: 18,
              color: drawerOpen ? p.primary : p.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageListPane extends HookConsumerWidget {
  const _MessageListPane({
    required this.conversationId,
    required this.currentUserId,
    required this.staffById,
    required this.fontScale,
    required this.onReply,
    required this.onNotify,
  });

  final String conversationId;
  final String currentUserId;
  final Map<String, StaffUser> staffById;
  final double fontScale;
  final void Function(ChatMessage message) onReply;
  final void Function(String message, {bool isError}) onNotify;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final messagesAsync = ref.watch(messagesProvider(conversationId));
    final scrollController = useScrollController();
    final prevCountRef = useRef<int>(0);
    final prevConvRef = useRef<String?>(null);

    final currentCount = messagesAsync.value?.length ?? 0;
    useEffect(() {
      final switchedConv = prevConvRef.value != conversationId;
      final grew = currentCount > prevCountRef.value;
      prevConvRef.value = conversationId;
      prevCountRef.value = currentCount;
      if (currentCount > 0 && (switchedConv || grew)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!scrollController.hasClients) return;
          final target = scrollController.position.maxScrollExtent;
          if (switchedConv) {
            scrollController.jumpTo(target);
          } else {
            scrollController.animateTo(
              target,
              duration: AppTheme.motionFast,
              curve: Curves.easeOut,
            );
          }
        });
      }
      return null;
    }, [conversationId, currentCount]);

    return ColoredBox(
      color: p.canvas,
      child: messagesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Lỗi tải tin nhắn: $err')),
        data: (messages) {
          if (messages.isEmpty) {
            return Center(
              child: Text(
                'Chưa có tin nhắn nào trong phòng này',
                style: TextStyle(color: p.inkMuted, fontSize: 13),
              ),
            );
          }
          final msgById = <String, ChatMessage>{
            for (final m in messages) m.id: m,
          };
          final earliestSeq = messages.first.seqId;
          final showLoadOlder = earliestSeq > 1;
          return ListView.builder(
            controller: scrollController,
            padding: const EdgeInsets.all(24),
            itemCount: messages.length + (showLoadOlder ? 1 : 0),
            itemBuilder: (_, index) {
              if (showLoadOlder && index == 0) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextButton.icon(
                      key: const Key('load_older_messages_btn'),
                      onPressed: () async {
                        final auth = ref.read(authControllerProvider);
                        if (!auth.isLiveServerMode || auth.accessToken == null) {
                          return;
                        }
                        final prefs = ref.read(appPreferencesProvider);
                        try {
                          final loaded = await ref
                              .read(chatRepositoryProvider)
                              .loadOlderMessages(
                                api: ref.read(hospitalApiClientProvider),
                                baseUrl: prefs.lanServerUrl,
                                accessToken: auth.accessToken!,
                                conversationId: messages.first.conversationId,
                                beforeSeqId: earliestSeq,
                              );
                          if (loaded == 0) {
                            onNotify('Đã hiển thị toàn bộ lịch sử tin nhắn.');
                          }
                        } catch (_) {
                          onNotify('Không thể tải thêm tin nhắn cũ.', isError: true);
                        }
                      },
                      icon: const Icon(Icons.history, size: 16),
                      label: const Text('Tải tin nhắn cũ hơn'),
                    ),
                  ),
                );
              }
              final msg = messages[showLoadOlder ? index - 1 : index];
              final isMine = msg.senderId == currentUserId;
              final sender = staffById[msg.senderId];
              final replied =
                  msg.replyToId != null ? msgById[msg.replyToId!] : null;
              return _MessageBubble(
                message: msg,
                repliedMessage: replied,
                senderAvatarVersion: sender?.avatarVersion ?? 0,
                senderPresence: sender?.presence,
                isMine: isMine,
                fontScale: fontScale,
                onReply: () => onReply(msg),
                onNotify: onNotify,
              );
            },
          );
        },
      ),
    );
  }
}

class _MessageBubble extends ConsumerWidget {
  const _MessageBubble({
    required this.message,
    this.repliedMessage,
    this.senderAvatarVersion = 0,
    this.senderPresence,
    required this.isMine,
    required this.fontScale,
    required this.onReply,
    required this.onNotify,
  });

  final ChatMessage message;
  final ChatMessage? repliedMessage;
  final int senderAvatarVersion;
  final PresenceStatus? senderPresence;
  final bool isMine;
  final double fontScale;
  final VoidCallback onReply;
  final void Function(String message, {bool isError}) onNotify;

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final ss = local.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final bodyWidget = switch (message.body) {
      TextMessageBody(:final text) => Text(
        text,
        style: TextStyle(
          color: isMine ? Colors.white : p.inkPrimary,
          fontSize: 14 * fontScale,
          height: 1.45,
        ),
      ),
      UrgentAlertMessageBody(:final text) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.warning_amber_outlined,
                size: 16,
                color: p.crimsonInk,
              ),
              const SizedBox(width: 8),
              Text(
                'Hội chẩn khẩn cấp',
                style: TextStyle(
                  color: p.crimsonInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: TextStyle(
              color: p.inkPrimary,
              fontWeight: FontWeight.w500,
              fontSize: 14 * fontScale,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          Builder(
            builder: (_) {
              final ackSet =
                  ref.watch(urgentMessageAcksProvider)[message.id] ??
                  const <String>{};
              final auth = ref.watch(authControllerProvider);
              final ackedByMe =
                  auth.user != null && ackSet.contains(auth.user!.id);
              return OutlinedButton.icon(
                key: Key('ack_urgent_${message.id}'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: ackedByMe ? p.leafGreenInk : p.crimsonInk,
                  side: BorderSide(
                    color: ackedByMe ? p.leafGreenBorder : p.crimsonBorder,
                  ),
                ),
                onPressed: ackedByMe
                    ? null
                    : () async {
                        final uid = auth.user?.id;
                        if (uid != null) {
                          ref
                              .read(urgentMessageAcksProvider.notifier)
                              .recordAck(message.id, uid);
                        }
                        if (auth.isLiveServerMode && auth.accessToken != null) {
                          try {
                            await ref
                                .read(hospitalApiClientProvider)
                                .ackUrgentMessage(
                                  baseUrl: ref
                                      .read(appPreferencesProvider)
                                      .lanServerUrl,
                                  accessToken: auth.accessToken!,
                                  conversationId: message.conversationId,
                                  messageId: message.id,
                                );
                          } catch (_) {
                            onNotify(
                              'Không gửi được xác nhận tiếp nhận.',
                              isError: true,
                            );
                          }
                        }
                      },
                icon: Icon(
                  ackedByMe ? Icons.check_circle_outline : Icons.done_all,
                  size: 14,
                ),
                label: Text(
                  ackSet.isEmpty
                      ? 'Đã tiếp nhận'
                      : 'Đã tiếp nhận (${ackSet.length})',
                  style: const TextStyle(fontSize: 12),
                ),
              );
            },
          ),
        ],
      ),
      ImageMessageBody() => ChatImageBubbleContent(
        body: message.body as ImageMessageBody,
        isMine: isMine,
      ),
      FileMessageBody() => ChatFileBubbleContent(
        body: message.body as FileMessageBody,
        isMine: isMine,
      ),
      VoiceMessageBody() => ChatVoiceBubbleContent(
        body: message.body as VoiceMessageBody,
        isMine: isMine,
      ),
      RecalledMessageBody() => Text(
        'Tin nhắn đã được thu hồi',
        style: TextStyle(
          color: isMine ? p.outgoingBubbleMeta : p.inkMuted,
          fontSize: 13,
        ),
      ),
    };

    final isUrgent = message.body is UrgentAlertMessageBody;
    final isRecalled = message.body is RecalledMessageBody;
    final bgColor = isUrgent
        ? p.crimsonSoft
        : (isMine ? p.outgoingBubbleBg : p.surface);

    final statusLabel = switch (message.status) {
      DeliveryStatus.queued => 'Chờ gửi',
      DeliveryStatus.sending => 'Đang gửi',
      DeliveryStatus.sent => 'Đã gửi',
      DeliveryStatus.delivered => 'Đã nhận',
      DeliveryStatus.seen => 'Đã xem',
      DeliveryStatus.failed => 'Lỗi gửi',
    };

    final messageContent = Padding(
      padding: EdgeInsets.fromLTRB(isUrgent ? 16 : 12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMine)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                message.senderName,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.primary,
                ),
              ),
            ),
          if (repliedMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isMine
                    ? Colors.white.withValues(alpha: 0.14)
                    : p.surfaceSubtle,
                borderRadius: BorderRadius.circular(6),
                border: Border(
                  left: BorderSide(
                    width: 2.5,
                    color: isMine ? Colors.white : p.primary,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    repliedMessage!.senderName,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isMine ? Colors.white : p.primary,
                    ),
                  ),
                  Text(
                    MessageMediaCodec.previewTextForBody(repliedMessage!.body),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: isMine ? p.outgoingBubbleMeta : p.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          bodyWidget,
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_formatTime(message.createdAt)} • $statusLabel',
                style: AppTheme.tabular(
                  TextStyle(
                    fontSize: 11,
                    color: isUrgent
                        ? p.crimsonInk
                        : (isMine ? p.outgoingBubbleMeta : p.inkMuted),
                  ),
                ),
              ),
              if (isMine && !isRecalled) ...[
                const SizedBox(width: 12),
                InkWell(
                  onTap: () {
                    final authNow = ref.read(authControllerProvider);
                    final prefs = ref.read(appPreferencesProvider);
                    ref
                        .read(chatRepositoryProvider)
                        .recallMessage(
                          message.id,
                          liveApi: authNow.isLiveServerMode
                              ? ref.read(hospitalApiClientProvider)
                              : null,
                          baseUrl: authNow.isLiveServerMode
                              ? prefs.lanServerUrl
                              : null,
                          accessToken: authNow.isLiveServerMode
                              ? authNow.accessToken
                              : null,
                          conversationId: message.conversationId,
                        );
                  },
                  child: Text(
                    'Thu hồi',
                    style: TextStyle(
                      fontSize: 11,
                      decoration: TextDecoration.underline,
                      color: isUrgent ? p.crimsonInk : p.outgoingBubbleMeta,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    final hasDownloadableMedia = message.body is ImageMessageBody ||
        message.body is FileMessageBody ||
        message.body is VoiceMessageBody;

    final bubble = GestureDetector(
      onSecondaryTapDown: (details) async {
        final pos = details.globalPosition;
        final action = await showMenu<String>(
          context: context,
          position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
          items: [
            if (!isRecalled) ...[
              const PopupMenuItem(
                value: 'copy',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.content_copy_outlined, size: 18),
                  title: Text('Sao chép nội dung'),
                ),
              ),
              const PopupMenuItem(
                value: 'reply',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.reply_outlined, size: 18),
                  title: Text('Trả lời tin nhắn'),
                ),
              ),
            ],
            if (hasDownloadableMedia)
              const PopupMenuItem(
                value: 'save',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.download_outlined, size: 18),
                  title: Text('Lưu tệp / ảnh về máy...'),
                ),
              ),
            if (isMine && !isRecalled) ...[
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'recall',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.undo_outlined,
                    size: 18,
                    color: p.crimsonInk,
                  ),
                  title: Text(
                    'Thu hồi tin nhắn',
                    style: TextStyle(color: p.crimsonInk),
                  ),
                ),
              ),
            ],
          ],
        );
        if (action == null || !context.mounted) return;
        switch (action) {
          case 'copy':
            final copyText = switch (message.body) {
              TextMessageBody(:final text) => text,
              UrgentAlertMessageBody(:final text) => text,
              ImageMessageBody(:final fileName) => fileName,
              FileMessageBody(:final fileName) => fileName,
              VoiceMessageBody(:final fileName) =>
                fileName ?? 'tin_nhan_thoai.wav',
              RecalledMessageBody() => '',
            };
            if (copyText.isNotEmpty) {
              await Clipboard.setData(ClipboardData(text: copyText));
              onNotify('Đã sao chép nội dung tin nhắn.');
            }
          case 'reply':
            onReply();
          case 'save':
            String? attId;
            String? localPath;
            String fileName = 'tep_dinh_kem';
            switch (message.body) {
              case ImageMessageBody(
                :final attachmentId,
                fileName: final fn,
                localPath: final lp,
              ):
                attId = attachmentId;
                fileName = fn;
                localPath = lp;
              case FileMessageBody(
                :final attachmentId,
                fileName: final fn,
                localPath: final lp,
              ):
                attId = attachmentId;
                fileName = fn;
                localPath = lp;
              case VoiceMessageBody(
                :final attachmentId,
                fileName: final fn,
                localPath: final lp,
              ):
                attId = attachmentId;
                fileName = fn ?? 'tin_nhan_thoai.wav';
                localPath = lp;
              default:
                break;
            }
            final saved = await ref
                .read(mediaCacheProvider.notifier)
                .saveAttachmentToDisk(
                  suggestedName: fileName,
                  attachmentId: attId,
                  localPath: localPath,
                );
            if (saved != null) {
              onNotify('Đã lưu tệp: $saved');
            }
          case 'recall':
            final authNow = ref.read(authControllerProvider);
            final prefs = ref.read(appPreferencesProvider);
            await ref
                .read(chatRepositoryProvider)
                .recallMessage(
                  message.id,
                  liveApi: authNow.isLiveServerMode
                      ? ref.read(hospitalApiClientProvider)
                      : null,
                  baseUrl: authNow.isLiveServerMode ? prefs.lanServerUrl : null,
                  accessToken: authNow.isLiveServerMode
                      ? authNow.accessToken
                      : null,
                  conversationId: message.conversationId,
                );
        }
      },
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUrgent
                ? p.crimsonBorder
                : (isMine ? p.outgoingBubbleBg : p.border),
          ),
        ),
        child: isUrgent
            ? ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Stack(
                  children: [
                    messageContent,
                    const Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: 3,
                      child: ColoredBox(color: AppTheme.crimsonUrgent),
                    ),
                  ],
                ),
              )
            : messageContent,
      ),
    );

    if (isMine) {
      return Align(alignment: Alignment.centerRight, child: bubble);
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 8),
            child: StaffAvatarWidget(
              userId: message.senderId,
              fullName: message.senderName,
              avatarVersion: senderAvatarVersion,
              size: 28,
              presence: senderPresence,
              dotBorderColor: p.canvas,
            ),
          ),
          Flexible(child: bubble),
        ],
      ),
    );
  }
}
