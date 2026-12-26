part of '../chat_shell_screen.dart';

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    this.peer,
    required this.selected,
    required this.compact,
    required this.onTap,
    this.onSecondaryTapDown,
  });

  final Conversation conversation;
  final StaffUser? peer;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;
  final GestureTapDownCallback? onSecondaryTapDown;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final iconData = switch (conversation.type) {
      ConversationType.department => Icons.local_hospital_outlined,
      ConversationType.group => Icons.groups_outlined,
      ConversationType.secretE2ee => Icons.enhanced_encryption_outlined,
      ConversationType.direct => Icons.person_outline,
    };

    return GestureDetector(
      onSecondaryTapDown: onSecondaryTapDown,
      child: Material(
        color: selected ? p.primarySoft : p.surface,
        child: ListTile(
        dense: compact,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 0 : 4,
        ),
        onTap: onTap,
        leading: peer != null
            ? StaffAvatarWidget(
                userId: peer!.id,
                fullName: peer!.fullName,
                avatarVersion: peer!.avatarVersion,
                size: 40,
                presence: peer!.presence,
                dotBorderColor: selected ? p.primarySoft : p.surface,
                borderRadius: 8,
              )
            : Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: conversation.hasUrgentUnread
                      ? p.crimsonSoft
                      : p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: conversation.hasUrgentUnread
                        ? p.crimsonBorder
                        : p.border,
                  ),
                ),
                child: Icon(
                  iconData,
                  size: 18,
                  color: conversation.hasUrgentUnread
                      ? p.crimsonInk
                      : p.primary,
                ),
              ),
        title: Text(
          conversation.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 13,
            color: p.inkPrimary,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            conversation.lastMessagePreview ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: conversation.hasUrgentUnread
                  ? p.crimsonInk
                  : p.inkSecondary,
            ),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (conversation.pinned)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  Icons.push_pin_outlined,
                  size: 14,
                  color: p.inkMuted,
                ),
              ),
            if (conversation.unreadCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: conversation.hasUrgentUnread
                      ? AppTheme.crimsonUrgent
                      : AppTheme.primaryBlue,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${conversation.unreadCount}',
                  style: AppTheme.tabular(
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }
}

class _SearchResultsList extends StatelessWidget {
  const _SearchResultsList({required this.resultsAsync});

  final AsyncValue<List<ChatMessage>> resultsAsync;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return resultsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Lỗi tìm kiếm: $err')),
      data: (items) {
        if (items.isEmpty) {
          return Center(
            child: Text(
              'Không tìm thấy tin nhắn phù hợp',
              style: TextStyle(color: p.inkMuted, fontSize: 13),
            ),
          );
        }
        return ListView.separated(
          itemCount: items.length,
          separatorBuilder: (_, _) => const Divider(),
          itemBuilder: (_, index) {
            final msg = items[index];
            final preview = switch (msg.body) {
              TextMessageBody(:final text) => text,
              UrgentAlertMessageBody(:final text) => '[KHẨN] $text',
              ImageMessageBody(:final fileName) => '[Ảnh] $fileName',
              FileMessageBody(:final fileName) => '[Tệp] $fileName',
              VoiceMessageBody(:final durationSeconds) =>
                '[Ghi âm] ${durationSeconds}s',
              RecalledMessageBody() => 'Tin nhắn đã thu hồi',
            };
            return ListTile(
              title: Text(
                msg.senderName,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: p.inkPrimary,
                ),
              ),
              subtitle: Text(
                preview,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.inkSecondary),
              ),
            );
          },
        );
      },
    );
  }
}

