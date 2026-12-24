import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path/path.dart' as p_path;
import '../../../core/services/app_storage_paths.dart';
import '../../../core/services/windows_clipboard_service.dart';
import 'package:record/record.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hospital_brand_widgets.dart';
import '../../../data/remote/hospital_api_client.dart';
import '../../../domain/models/call_models.dart';
import '../../../domain/models/conversation.dart';
import '../../../domain/models/message.dart';
import '../../../domain/models/message_media_codec.dart';
import '../../../domain/models/staff_user.dart';
import '../../admin/presentation/admin_provisioning_screen.dart';
import '../../auth/providers/auth_providers.dart';
import '../../call/presentation/calls_screen.dart';
import '../../call/presentation/incoming_call_overlay.dart';
import '../../call/providers/call_providers.dart';
import '../../org/presentation/org_directory_screen.dart';
import '../../org/providers/org_providers.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../settings/providers/settings_providers.dart';
import '../../updater/presentation/update_ready_banner.dart';
import '../providers/chat_providers.dart';
import '../providers/media_providers.dart';
import 'chat_media_widgets.dart';
import 'create_conversation_dialog.dart';

enum _ConvFilter { all, unread, department, urgent }

class ChatShellScreen extends HookConsumerWidget {
  const ChatShellScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final settings = ref.watch(settingsControllerProvider);
    final p = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navTab = useState(0); // 0=Chat, 1=Directory, 2=Calls, 3=Admin, 4=Settings
    final filter = useState(_ConvFilter.all);
    final showInfoDrawer = useState(settings.showRoomInfoByDefault);
    final conversationsAsync = ref.watch(conversationsProvider);
    final selectedId = ref.watch(selectedConversationIdProvider);
    final searchQuery = ref.watch(searchQueryProvider);
    final searchResultsAsync = ref.watch(searchResultsProvider);

    final searchController = useTextEditingController();
    final searchFocus = useFocusNode();
    final composerController = useTextEditingController();
    final unlockPinController = useTextEditingController();
    final unlockPinError = useState<String?>(null);
    final isUrgent = useState(false);
    final replyingToMessage = useState<ChatMessage?>(null);
    final isUploadingMedia = useState(false);
    final isReconnectingLan = useState(false);
    final isRecordingVoice = useState(false);
    final recordSeconds = useState(0);
    final recordPathRef = useRef<String?>(null);
    final recordTimerRef = useRef<Timer?>(null);
    final recorder = useMemoized(AudioRecorder.new);
    final idleTimerRef = useRef<Timer?>(null);

    useEffect(() {
      return () {
        recordTimerRef.value?.cancel();
        recorder.dispose();
      };
    }, [recorder]);

    void resetIdleTimer() {
      idleTimerRef.value?.cancel();
      if (!auth.isAuthenticated || auth.isLocked) return;
      idleTimerRef.value = Timer(
        Duration(minutes: settings.autoLockMinutes),
        () {
          if (ref.read(authControllerProvider).isAuthenticated &&
              !ref.read(authControllerProvider).isLocked) {
            ref.read(authControllerProvider.notifier).lockWorkspace();
          }
        },
      );
    }

    useEffect(() {
      resetIdleTimer();
      return () => idleTimerRef.value?.cancel();
    }, [auth.isAuthenticated, auth.isLocked, settings.autoLockMinutes]);

    useEffect(() {
      showInfoDrawer.value = settings.showRoomInfoByDefault;
      return null;
    }, [settings.showRoomInfoByDefault]);

    useEffect(() {
      if (!auth.isLocked) {
        unlockPinController.clear();
        unlockPinError.value = null;
      }
      return null;
    }, [auth.isLocked]);

    final allConversations = conversationsAsync.value ?? const <Conversation>[];
    final conversations = allConversations.where((c) {
      return switch (filter.value) {
        _ConvFilter.all => true,
        _ConvFilter.unread => c.unreadCount > 0,
        _ConvFilter.department => c.type == ConversationType.department,
        _ConvFilter.urgent => c.hasUrgentUnread,
      };
    }).toList();

    final activeConversation = allConversations.isEmpty
        ? null
        : allConversations.firstWhere(
            (c) => c.id == selectedId,
            orElse: () => allConversations.first,
          );

    useEffect(() {
      if (activeConversation != null && selectedId == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref
              .read(selectedConversationIdProvider.notifier)
              .select(activeConversation.id);
        });
      }
      return null;
    }, [activeConversation?.id, selectedId]);

    useEffect(() {
      if (activeConversation != null) {
        final draft = ref
            .read(chatRepositoryProvider)
            .loadDraft(activeConversation.id);
        composerController.text = draft;
      }
      replyingToMessage.value = null;
      return null;
    }, [activeConversation?.id]);

    Future<void> sendMessage() async {
      final conv = activeConversation;
      final user = auth.user;
      if (conv == null || user == null) return;
      final text = composerController.text;
      if (text.trim().isEmpty) return;

      if (isUrgent.value && settings.confirmBeforeUrgentSend) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Xác nhận gửi Tin nhắn Khẩn'),
            content: const Text(
              'Tin nhắn này sẽ phát cảnh báo ưu tiên tới toàn bộ thành viên trong phòng trực. Tiếp tục gửi?',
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
                child: const Text('Gửi khẩn'),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return;
      }

      composerController.clear();
      final replyId = replyingToMessage.value?.id;
      replyingToMessage.value = null;
      final prefs = ref.read(appPreferencesProvider);
      await ref
          .read(chatRepositoryProvider)
          .sendTextMessage(
            conversationId: conv.id,
            senderId: user.id,
            senderName: user.fullName,
            text: text,
            isUrgent: isUrgent.value,
            replyToId: replyId,
            liveApi: auth.isLiveServerMode
                ? ref.read(hospitalApiClientProvider)
                : null,
            baseUrl: auth.isLiveServerMode ? prefs.lanServerUrl : null,
            accessToken: auth.isLiveServerMode ? auth.accessToken : null,
          );
      isUrgent.value = false;
    }

    void showChatSnack(String message, {bool isError = false}) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: isError ? AppTheme.crimsonUrgent : null,
            behavior: SnackBarBehavior.floating,
          ),
        );
    }

    Future<bool> sendMediaBytes({
      required String fileName,
      required Uint8List bytes,
      String? localPath,
      bool? forceImageOnly,
    }) async {
      final conv = activeConversation;
      final user = auth.user;
      if (conv == null || user == null) return false;

      if (bytes.isEmpty) {
        showChatSnack('Tệp rỗng, không thể gửi.', isError: true);
        return false;
      }
      if (bytes.length > 25 * 1024 * 1024) {
        showChatSnack('Dung lượng tệp vượt giới hạn 25 MB.', isError: true);
        return false;
      }

      final ext = p_path.extension(fileName).replaceFirst('.', '').toLowerCase();
      const blockedExts = {
        'exe',
        'dll',
        'bat',
        'cmd',
        'ps1',
        'msi',
        'scr',
        'vbs',
        'js',
        'com',
      };
      if (blockedExts.contains(ext)) {
        showChatSnack(
          'Không cho phép gửi tệp thực thi (.$ext) vì lý do bảo mật.',
          isError: true,
        );
        return false;
      }

      const imageExts = {'png', 'jpg', 'jpeg', 'webp', 'gif'};
      final isImage = forceImageOnly ?? imageExts.contains(ext);

      isUploadingMedia.value = true;
      try {
        final prefs = ref.read(appPreferencesProvider);
        final res = await ref
            .read(chatRepositoryProvider)
            .sendMediaMessage(
              conversationId: conv.id,
              senderId: user.id,
              senderName: user.fullName,
              kind: isImage ? 'image' : 'file',
              fileName: fileName,
              mimeType: MessageMediaCodec.mimeFromExtension(fileName),
              bytes: bytes,
              localPath: localPath,
              liveApi: auth.isLiveServerMode
                  ? ref.read(hospitalApiClientProvider)
                  : null,
              baseUrl: auth.isLiveServerMode ? prefs.lanServerUrl : null,
              accessToken: auth.isLiveServerMode ? auth.accessToken : null,
            );
        if (res.error != null) {
          showChatSnack(res.error!, isError: true);
          return false;
        }
        if (res.attachmentId != null) {
          ref
              .read(mediaCacheProvider.notifier)
              .setBytes(res.attachmentId!, bytes);
        }
        return true;
      } finally {
        if (context.mounted) isUploadingMedia.value = false;
      }
    }

    Future<void> handleClipboardPaste() async {
      final conv = activeConversation;
      if (conv == null || isUploadingMedia.value) return;

      final media = await WindowsClipboardService.readPayload();
      if (!context.mounted) return;

      if (media.filePaths.isNotEmpty) {
        var sentCount = 0;
        for (final path in media.filePaths) {
          try {
            final file = File(path);
            if (!await file.exists()) continue;
            final bytes = await file.readAsBytes();
            final ok = await sendMediaBytes(
              fileName: p_path.basename(path),
              bytes: bytes,
              localPath: path,
            );
            if (ok) sentCount++;
          } catch (err) {
            showChatSnack(
              'Không thể đọc tệp ${p_path.basename(path)}: $err',
              isError: true,
            );
          }
        }
        if (sentCount > 0) {
          showChatSnack('Đã dán & gửi $sentCount tệp.');
        }
        return;
      }

      if (media.imagePngBytes != null) {
        final ok = await sendMediaBytes(
          fileName: 'anh_dan_${DateTime.now().millisecondsSinceEpoch}.png',
          bytes: media.imagePngBytes!,
          forceImageOnly: true,
        );
        if (ok) {
          showChatSnack('Đã dán & gửi hình ảnh.');
        }
        return;
      }

      // Standard plain-text paste at current cursor selection.
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      final clipText = clip?.text;
      if (clipText == null || clipText.isEmpty || !context.mounted) return;
      final value = composerController.value;
      final sel = value.selection;
      final start = sel.isValid ? sel.start : value.text.length;
      final end = sel.isValid ? sel.end : value.text.length;
      final newText = value.text.replaceRange(start, end, clipText);
      final newOffset = start + clipText.length;
      composerController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newOffset),
      );
      await ref.read(chatRepositoryProvider).saveDraft(conv.id, newText);
    }

    Future<void> pickAndSendMedia({required bool imageOnly}) async {
      final conv = activeConversation;
      final user = auth.user;
      if (conv == null || user == null) return;

      final typeGroup = imageOnly
          ? const XTypeGroup(
              label: 'Hình ảnh',
              extensions: ['png', 'jpg', 'jpeg', 'webp', 'gif'],
            )
          : const XTypeGroup(
              label: 'Tài liệu / Tệp nội bộ',
              extensions: [
                'pdf',
                'docx',
                'xlsx',
                'pptx',
                'zip',
                'txt',
                'csv',
                'dcm',
                'mp4',
                'mp3',
                'wav',
                'ogg',
                'm4a',
              ],
            );

      final picked = await openFile(acceptedTypeGroups: [typeGroup]);
      if (picked == null || !context.mounted) return;

      final bytes = await picked.readAsBytes();
      await sendMediaBytes(
        fileName: picked.name,
        bytes: bytes,
        localPath: picked.path,
        forceImageOnly: imageOnly,
      );
    }

    Future<void> startVoiceRecording() async {
      try {
        final hasPerm = await recorder.hasPermission();
        if (!hasPerm) {
          showChatSnack(
            'Chưa được cấp quyền sử dụng micro trên máy tính.',
            isError: true,
          );
          return;
        }
        final recDir = await AppStoragePaths.voiceCacheDir();
        final filePath = p_path.join(
          recDir.path,
          'voice_${DateTime.now().millisecondsSinceEpoch}.wav',
        );
        await recorder.start(
          const RecordConfig(encoder: AudioEncoder.wav),
          path: filePath,
        );
        recordPathRef.value = filePath;
        recordSeconds.value = 0;
        isRecordingVoice.value = true;
        recordTimerRef.value?.cancel();
        recordTimerRef.value = Timer.periodic(
          const Duration(seconds: 1),
          (_) => recordSeconds.value = recordSeconds.value + 1,
        );
      } catch (err) {
        showChatSnack('Không thể bắt đầu ghi âm: $err', isError: true);
      }
    }

    Future<void> cancelVoiceRecording() async {
      recordTimerRef.value?.cancel();
      recordTimerRef.value = null;
      isRecordingVoice.value = false;
      recordSeconds.value = 0;
      try {
        final path = await recorder.stop();
        if (path != null) {
          final f = File(path);
          if (await f.exists()) await f.delete();
        }
      } catch (_) {}
      recordPathRef.value = null;
    }

    Future<void> sendVoiceRecording() async {
      final conv = activeConversation;
      final user = auth.user;
      final durationSec = recordSeconds.value > 0 ? recordSeconds.value : 1;
      recordTimerRef.value?.cancel();
      recordTimerRef.value = null;
      isRecordingVoice.value = false;
      recordSeconds.value = 0;

      if (conv == null || user == null) {
        try {
          await recorder.stop();
        } catch (_) {}
        return;
      }

      String? path;
      try {
        path = await recorder.stop();
      } catch (err) {
        showChatSnack('Lỗi dừng ghi âm: $err', isError: true);
        return;
      }
      path ??= recordPathRef.value;
      recordPathRef.value = null;
      if (path == null) return;
      final f = File(path);
      if (!await f.exists()) return;
      final bytes = await f.readAsBytes();
      if (bytes.length < 44) {
        showChatSnack('Bản ghi âm quá ngắn.', isError: true);
        return;
      }

      isUploadingMedia.value = true;
      try {
        final prefs = ref.read(appPreferencesProvider);
        final fileName = 'ghi_am_${DateTime.now().millisecondsSinceEpoch}.wav';
        final res = await ref
            .read(chatRepositoryProvider)
            .sendMediaMessage(
              conversationId: conv.id,
              senderId: user.id,
              senderName: user.fullName,
              kind: 'voice',
              fileName: fileName,
              mimeType: 'audio/wav',
              bytes: bytes,
              durationSeconds: durationSec,
              localPath: path,
              liveApi: auth.isLiveServerMode
                  ? ref.read(hospitalApiClientProvider)
                  : null,
              baseUrl: auth.isLiveServerMode ? prefs.lanServerUrl : null,
              accessToken: auth.isLiveServerMode ? auth.accessToken : null,
            );
        if (res.error != null) {
          showChatSnack(res.error!, isError: true);
        } else if (res.attachmentId != null) {
          ref
              .read(mediaCacheProvider.notifier)
              .setTempPath(res.attachmentId!, path);
        }
      } finally {
        if (context.mounted) isUploadingMedia.value = false;
      }
    }

    Future<void> openCreateConversationDialog() async {
      final staffNow =
          ref.read(staffDirectoryProvider).value ?? const <StaffUser>[];
      final createdId = await showCreateConversationDialog(
        context: context,
        ref: ref,
        staff: staffNow,
        currentUserId: auth.user?.id,
      );
      if (createdId != null) {
        ref.read(selectedConversationIdProvider.notifier).select(createdId);
      }
    }

    if (auth.isLocked) {
      final requirePin =
          settings.quickLockPinEnabled && settings.quickLockPin.isNotEmpty;
      void attemptUnlock() {
        if (!requirePin) {
          ref.read(authControllerProvider.notifier).unlockWorkspace();
          return;
        }
        final ok = ref
            .read(settingsControllerProvider.notifier)
            .verifyQuickLockPin(unlockPinController.text);
        if (ok) {
          unlockPinError.value = null;
          unlockPinController.clear();
          ref.read(authControllerProvider.notifier).unlockWorkspace();
        } else {
          unlockPinError.value = 'Mã PIN chưa chính xác. Vui lòng thử lại.';
        }
      }

      return Scaffold(
        backgroundColor: AppTheme.railNavy,
        body: Center(
          child: Container(
            width: 380,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const HospitalAppLogo(size: 56, radius: 14),
                const SizedBox(height: 16),
                Text(
                  'Ứng dụng đang khóa nhanh',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: p.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  auth.user?.employeeCode ?? '',
                  style: AppTheme.tabular(
                    TextStyle(
                      fontSize: 13,
                      color: p.inkSecondary,
                    ),
                  ),
                ),
                if (requirePin) ...[
                  const SizedBox(height: 20),
                  TextField(
                    key: const Key('unlock_pin_field'),
                    controller: unlockPinController,
                    obscureText: true,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onSubmitted: (_) => attemptUnlock(),
                    decoration: InputDecoration(
                      labelText: 'Nhập mã PIN mở khóa',
                      counterText: '',
                      errorText: unlockPinError.value,
                      prefixIcon: const Icon(Icons.pin_outlined, size: 18),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: attemptUnlock,
                    child: const Text('Mở khóa'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => ref
                      .read(authControllerProvider.notifier)
                      .signOutForShiftChange(),
                  child: const Text('Đăng xuất đổi ca'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final rustInfo = ref.watch(rustCoreServiceProvider).ping();
    final isAdmin = auth.user?.canOpenAdminPortal ?? false;
    final staffList =
        ref.watch(staffDirectoryProvider).value ?? const <StaffUser>[];
    final staffById = <String, StaffUser>{
      for (final s in staffList) s.id: s,
    };

    final bodyContent = switch (navTab.value) {
      1 => OrgDirectoryScreen(onOpenChat: () => navTab.value = 0),
      2 => const CallsScreen(),
      3 => const AdminProvisioningScreen(),
      4 => const SettingsScreen(),
      _ => LayoutBuilder(
        builder: (context, constraints) {
          final canShowDrawer =
              showInfoDrawer.value && constraints.maxWidth >= 1120;
          return Row(
            children: [
              // Conversation list & Vietnamese FTS5 search pane (320px)
              SizedBox(
                width: 320,
                child: Material(
                  color: p.surface,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: searchController,
                                focusNode: searchFocus,
                                onChanged: (value) => ref
                                    .read(searchQueryProvider.notifier)
                                    .setQuery(value),
                                decoration: InputDecoration(
                                  hintText: 'Tìm tin nhắn',
                                  prefixIcon: Icon(
                                    Icons.search_outlined,
                                    size: 18,
                                    color: p.inkMuted,
                                  ),
                                  suffixIcon: searchQuery.isEmpty
                                      ? const Padding(
                                          padding: EdgeInsets.only(right: 8),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [KeycapBadge('Ctrl+K')],
                                          ),
                                        )
                                      : IconButton(
                                          icon: const Icon(
                                            Icons.close_outlined,
                                            size: 16,
                                          ),
                                          onPressed: () {
                                            searchController.clear();
                                            ref
                                                .read(
                                                  searchQueryProvider.notifier,
                                                )
                                                .setQuery('');
                                          },
                                        ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Tạo nhóm / phòng mới',
                              onPressed: openCreateConversationDialog,
                              style: IconButton.styleFrom(
                                backgroundColor: p.surfaceSubtle,
                                foregroundColor: p.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: Row(
                          children: [
                            HospitalFilterChip(
                              label: 'Tất cả',
                              selected: filter.value == _ConvFilter.all,
                              onTap: () => filter.value = _ConvFilter.all,
                            ),
                            const SizedBox(width: 8),
                            HospitalFilterChip(
                              label: 'Chưa đọc',
                              selected: filter.value == _ConvFilter.unread,
                              onTap: () => filter.value = _ConvFilter.unread,
                            ),
                            const SizedBox(width: 8),
                            HospitalFilterChip(
                              label: 'Khoa/Phòng',
                              selected: filter.value == _ConvFilter.department,
                              onTap: () =>
                                  filter.value = _ConvFilter.department,
                            ),
                            const SizedBox(width: 8),
                            HospitalFilterChip(
                              label: 'Khẩn',
                              selected: filter.value == _ConvFilter.urgent,
                              urgentTone: true,
                              onTap: () => filter.value = _ConvFilter.urgent,
                            ),
                          ],
                        ),
                      ),
                      const Divider(),
                      Expanded(
                        child: searchQuery.trim().isNotEmpty
                            ? _SearchResultsList(
                                resultsAsync: searchResultsAsync,
                              )
                            : conversations.isEmpty
                            ? Center(
                                child: Text(
                                  'Không có cuộc trò chuyện phù hợp',
                                  style: TextStyle(
                                    color: p.inkMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: conversations.length,
                                separatorBuilder: (_, _) => const Divider(),
                                itemBuilder: (context, index) {
                                  final conv = conversations[index];
                                  final selected =
                                      conv.id == activeConversation?.id;
                                  final peer = conv.peerUserId == null
                                      ? null
                                      : staffById[conv.peerUserId!];
                                  return _ConversationTile(
                                    conversation: conv,
                                    peer: peer,
                                    selected: selected,
                                    compact: settings.compactConversationList,
                                    onTap: () => ref
                                        .read(
                                          selectedConversationIdProvider
                                              .notifier,
                                        )
                                        .select(conv.id),
                                    onSecondaryTapDown: (details) async {
                                      final pos = details.globalPosition;
                                      final canLeaveLive =
                                          auth.isLiveServerMode &&
                                          conv.type != ConversationType.direct;
                                      final action = await showMenu<String>(
                                        context: context,
                                        position: RelativeRect.fromLTRB(
                                          pos.dx,
                                          pos.dy,
                                          pos.dx,
                                          pos.dy,
                                        ),
                                        items: [
                                          PopupMenuItem(
                                            value: 'pin',
                                            child: ListTile(
                                              dense: true,
                                              contentPadding: EdgeInsets.zero,
                                              leading: const Icon(
                                                Icons.push_pin_outlined,
                                                size: 18,
                                              ),
                                              title: Text(
                                                conv.pinned
                                                    ? 'Bỏ ghim cuộc trò chuyện'
                                                    : 'Ghim cuộc trò chuyện',
                                              ),
                                            ),
                                          ),
                                          if (conv.unreadCount > 0 ||
                                              conv.hasUrgentUnread)
                                            const PopupMenuItem(
                                              value: 'mark_read',
                                              child: ListTile(
                                                dense: true,
                                                contentPadding: EdgeInsets.zero,
                                                leading: Icon(
                                                  Icons.mark_chat_read_outlined,
                                                  size: 18,
                                                ),
                                                title: Text('Đánh dấu đã đọc'),
                                              ),
                                            ),
                                          const PopupMenuItem(
                                            value: 'audio',
                                            child: ListTile(
                                              dense: true,
                                              contentPadding: EdgeInsets.zero,
                                              leading: Icon(
                                                Icons.call_outlined,
                                                size: 18,
                                              ),
                                              title: Text('Gọi thoại'),
                                            ),
                                          ),
                                          const PopupMenuItem(
                                            value: 'video',
                                            child: ListTile(
                                              dense: true,
                                              contentPadding: EdgeInsets.zero,
                                              leading: Icon(
                                                Icons.videocam_outlined,
                                                size: 18,
                                              ),
                                              title: Text('Gọi video'),
                                            ),
                                          ),
                                          const PopupMenuItem(
                                            value: 'info',
                                            child: ListTile(
                                              dense: true,
                                              contentPadding: EdgeInsets.zero,
                                              leading: Icon(
                                                Icons.info_outline,
                                                size: 18,
                                              ),
                                              title: Text(
                                                'Thông tin & thành viên',
                                              ),
                                            ),
                                          ),
                                          const PopupMenuDivider(),
                                          if (canLeaveLive)
                                            PopupMenuItem(
                                              value: 'leave',
                                              child: ListTile(
                                                dense: true,
                                                contentPadding: EdgeInsets.zero,
                                                leading: Icon(
                                                  Icons.exit_to_app_outlined,
                                                  size: 18,
                                                  color: p.crimsonInk,
                                                ),
                                                title: Text(
                                                  'Rời khỏi nhóm',
                                                  style: TextStyle(
                                                    color: p.crimsonInk,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          PopupMenuItem(
                                            value: 'delete_local',
                                            child: ListTile(
                                              dense: true,
                                              contentPadding: EdgeInsets.zero,
                                              leading: Icon(
                                                Icons.delete_outline,
                                                size: 18,
                                                color: p.crimsonInk,
                                              ),
                                              title: Text(
                                                'Xóa khỏi danh sách cục bộ',
                                                style: TextStyle(
                                                  color: p.crimsonInk,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                      if (action == null || !context.mounted) {
                                        return;
                                      }
                                      final repo = ref.read(
                                        chatRepositoryProvider,
                                      );
                                      switch (action) {
                                        case 'pin':
                                          await repo.setConversationPinned(
                                            conv.id,
                                            !conv.pinned,
                                          );
                                        case 'mark_read':
                                          await repo.markConversationRead(
                                            conv.id,
                                          );
                                        case 'audio':
                                          await ref
                                              .read(
                                                callControllerProvider.notifier,
                                              )
                                              .startCall(
                                                conversationId: conv.id,
                                                peerName: conv.title,
                                                mediaType: CallMediaType.audio,
                                                isGroup:
                                                    conv.type !=
                                                    ConversationType.direct,
                                              );
                                        case 'video':
                                          await ref
                                              .read(
                                                callControllerProvider.notifier,
                                              )
                                              .startCall(
                                                conversationId: conv.id,
                                                peerName: conv.title,
                                                mediaType: CallMediaType.video,
                                                isGroup:
                                                    conv.type !=
                                                    ConversationType.direct,
                                              );
                                        case 'info':
                                          ref
                                              .read(
                                                selectedConversationIdProvider
                                                    .notifier,
                                              )
                                              .select(conv.id);
                                          showInfoDrawer.value = true;
                                        case 'leave':
                                          final authNow = ref.read(
                                            authControllerProvider,
                                          );
                                          final prefs = ref.read(
                                            appPreferencesProvider,
                                          );
                                          if (authNow.user != null &&
                                              authNow.accessToken != null) {
                                            try {
                                              await ref
                                                  .read(
                                                    hospitalApiClientProvider,
                                                  )
                                                  .removeConversationMember(
                                                    baseUrl: prefs.lanServerUrl,
                                                    accessToken:
                                                        authNow.accessToken!,
                                                    conversationId: conv.id,
                                                    userId: authNow.user!.id,
                                                  );
                                            } on HospitalApiException catch (
                                              err
                                            ) {
                                              showChatSnack(
                                                err.message,
                                                isError: true,
                                              );
                                              return;
                                            }
                                          }
                                          await repo.deleteLocalConversation(
                                            conv.id,
                                          );
                                          if (selectedId == conv.id) {
                                            ref
                                                .read(
                                                  selectedConversationIdProvider
                                                      .notifier,
                                                )
                                                .select('');
                                          }
                                          showChatSnack('Đã rời khỏi nhóm.');
                                        case 'delete_local':
                                          await repo.deleteLocalConversation(
                                            conv.id,
                                          );
                                          if (selectedId == conv.id) {
                                            ref
                                                .read(
                                                  selectedConversationIdProvider
                                                      .notifier,
                                                )
                                                .select('');
                                          }
                                          showChatSnack(
                                            'Đã xóa cuộc trò chuyện khỏi danh sách cục bộ.',
                                          );
                                      }
                                    },
                                  );
                                },
                              ),
                      ),
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: auth.isLiveServerMode
                                    ? p.leafGreenDot
                                    : p.amberDot,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${auth.isLiveServerMode ? "LAN Connected" : "Offline Preview"} • $rustInfo',
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.tabular(
                                  TextStyle(
                                    fontSize: 12,
                                    color: p.inkMuted,
                                  ),
                                ),
                              ),
                            ),
                            if (!auth.isLiveServerMode)
                              Tooltip(
                                message: 'Thử kết nối lại máy chủ LAN nội bộ',
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: isReconnectingLan.value
                                      ? null
                                      : () async {
                                          isReconnectingLan.value = true;
                                          final err = await ref
                                              .read(
                                                authControllerProvider.notifier,
                                              )
                                              .tryReconnectLiveSession();
                                          if (!context.mounted) return;
                                          isReconnectingLan.value = false;
                                          if (err != null) {
                                            showChatSnack(err, isError: true);
                                          } else {
                                            showChatSnack(
                                              'Đã kết nối lại máy chủ LAN.',
                                            );
                                          }
                                        },
                                  child: Text(
                                    isReconnectingLan.value
                                        ? 'Đang kết nối...'
                                        : 'Kết nối lại LAN',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              // Active conversation workspace
              Expanded(
                child: activeConversation == null
                    ? ColoredBox(
                        color: p.canvas,
                        child: Center(
                          child: Text(
                            'Chọn một cuộc trò chuyện để bắt đầu',
                            style: TextStyle(color: p.inkMuted, fontSize: 13),
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          _ConversationHeader(
                            conversation: activeConversation,
                            peer: activeConversation.peerUserId == null
                                ? null
                                : staffById[activeConversation.peerUserId!],
                            drawerOpen: canShowDrawer,
                            onToggleDrawer: () =>
                                showInfoDrawer.value = !showInfoDrawer.value,
                          ),
                          const Divider(),
                          Expanded(
                            child: _MessageListPane(
                              conversationId: activeConversation.id,
                              currentUserId: auth.user?.id ?? '',
                              staffById: staffById,
                              fontScale: settings.messageFontScale,
                              onReply: (msg) => replyingToMessage.value = msg,
                              onNotify: showChatSnack,
                            ),
                          ),
                          const Divider(),
                          if (replyingToMessage.value != null)
                            Container(
                              color: p.surfaceSubtle,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 3,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: p.primary,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Trả lời ${replyingToMessage.value!.senderName}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: p.primary,
                                          ),
                                        ),
                                        Text(
                                          MessageMediaCodec.previewTextForBody(
                                            replyingToMessage.value!.body,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: p.inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Hủy trả lời',
                                    iconSize: 16,
                                    onPressed: () =>
                                        replyingToMessage.value = null,
                                    icon: const Icon(Icons.close_outlined),
                                  ),
                                ],
                              ),
                            ),
                          Container(
                            color: p.surface,
                            padding: const EdgeInsets.all(12),
                            child: isRecordingVoice.value
                                ? Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: p.crimsonDot,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Đang ghi âm • ${MessageMediaCodec.formatDuration(recordSeconds.value)}',
                                        style: AppTheme.tabular(
                                          TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: p.inkPrimary,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      TextButton(
                                        onPressed: cancelVoiceRecording,
                                        child: Text(
                                          'Hủy',
                                          style: TextStyle(color: p.crimsonInk),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      FilledButton.icon(
                                        onPressed: sendVoiceRecording,
                                        icon: const Icon(
                                          Icons.send_outlined,
                                          size: 16,
                                        ),
                                        label: const Text('Gửi ghi âm'),
                                      ),
                                    ],
                                  )
                                : Row(
                                    children: [
                                      IconButton(
                                        tooltip: isUrgent.value
                                            ? 'Đang bật Tin nhắn Khẩn'
                                            : 'Đánh dấu Tin nhắn Khẩn / Hội chẩn',
                                        onPressed: () =>
                                            isUrgent.value = !isUrgent.value,
                                        style: IconButton.styleFrom(
                                          backgroundColor: isUrgent.value
                                              ? p.crimsonSoft
                                              : p.surfaceSubtle,
                                          foregroundColor: isUrgent.value
                                              ? p.crimsonInk
                                              : p.inkSecondary,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.warning_amber_outlined,
                                          size: 18,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        tooltip: 'Gửi hình ảnh',
                                        onPressed: isUploadingMedia.value
                                            ? null
                                            : () => pickAndSendMedia(
                                                imageOnly: true,
                                              ),
                                        icon: Icon(
                                          Icons.image_outlined,
                                          size: 18,
                                          color: p.inkSecondary,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Gửi tệp đính kèm',
                                        onPressed: isUploadingMedia.value
                                            ? null
                                            : () => pickAndSendMedia(
                                                imageOnly: false,
                                              ),
                                        icon: Icon(
                                          Icons.attach_file_outlined,
                                          size: 18,
                                          color: p.inkSecondary,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Ghi âm tin nhắn thoại',
                                        onPressed: isUploadingMedia.value
                                            ? null
                                            : startVoiceRecording,
                                        icon: Icon(
                                          Icons.mic_outlined,
                                          size: 18,
                                          color: p.inkSecondary,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Actions(
                                          actions: <Type, Action<Intent>>{
                                            PasteTextIntent:
                                                CallbackAction<PasteTextIntent>(
                                                  onInvoke: (_) {
                                                    unawaited(
                                                      handleClipboardPaste(),
                                                    );
                                                    return null;
                                                  },
                                                ),
                                          },
                                          child: settings.enterToSend
                                              ? TextField(
                                                  controller:
                                                      composerController,
                                                  contextMenuBuilder: (
                                                    ctx,
                                                    editableState,
                                                  ) {
                                                    final items = editableState
                                                        .contextMenuButtonItems
                                                        .where(
                                                          (it) =>
                                                              it.type !=
                                                              ContextMenuButtonType
                                                                  .paste,
                                                        )
                                                        .toList();
                                                    items.add(
                                                      ContextMenuButtonItem(
                                                        label:
                                                            'Dán (văn bản / ảnh / tệp)',
                                                        onPressed: () {
                                                          ContextMenuController
                                                              .removeAny();
                                                          unawaited(
                                                            handleClipboardPaste(),
                                                          );
                                                        },
                                                      ),
                                                    );
                                                    return AdaptiveTextSelectionToolbar.buttonItems(
                                                      anchors: editableState
                                                          .contextMenuAnchors,
                                                      buttonItems: items,
                                                    );
                                                  },
                                                  onChanged: (value) => ref
                                                      .read(
                                                        chatRepositoryProvider,
                                                      )
                                                      .saveDraft(
                                                        activeConversation.id,
                                                        value,
                                                      ),
                                                  onSubmitted: (_) =>
                                                      sendMessage(),
                                                  decoration: InputDecoration(
                                                    hintText: isUrgent.value
                                                        ? 'Nội dung cảnh báo / hội chẩn khẩn'
                                                        : 'Nhập tin nhắn nội bộ (Ctrl+V để dán ảnh/tệp)',
                                                    filled: true,
                                                    fillColor: isUrgent.value
                                                        ? p.crimsonSoft
                                                        : null,
                                                    enabledBorder: isUrgent.value
                                                        ? OutlineInputBorder(
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  8,
                                                                ),
                                                            borderSide: BorderSide(
                                                              color: p
                                                                  .crimsonBorder,
                                                            ),
                                                          )
                                                        : null,
                                                  ),
                                                )
                                              : CallbackShortcuts(
                                                  bindings: {
                                                    const SingleActivator(
                                                      LogicalKeyboardKey.enter,
                                                      control: true,
                                                    ): sendMessage,
                                                  },
                                                  child: TextField(
                                                    controller:
                                                        composerController,
                                                    contextMenuBuilder: (
                                                      ctx,
                                                      editableState,
                                                    ) {
                                                      final items = editableState
                                                          .contextMenuButtonItems
                                                          .where(
                                                            (it) =>
                                                                it.type !=
                                                                ContextMenuButtonType
                                                                    .paste,
                                                          )
                                                          .toList();
                                                      items.add(
                                                        ContextMenuButtonItem(
                                                          label:
                                                              'Dán (văn bản / ảnh / tệp)',
                                                          onPressed: () {
                                                            ContextMenuController
                                                                .removeAny();
                                                            unawaited(
                                                              handleClipboardPaste(),
                                                            );
                                                          },
                                                        ),
                                                      );
                                                      return AdaptiveTextSelectionToolbar.buttonItems(
                                                        anchors: editableState
                                                            .contextMenuAnchors,
                                                        buttonItems: items,
                                                      );
                                                    },
                                                    minLines: 1,
                                                    maxLines: 4,
                                                    keyboardType:
                                                        TextInputType.multiline,
                                                    onChanged: (value) => ref
                                                        .read(
                                                          chatRepositoryProvider,
                                                        )
                                                        .saveDraft(
                                                          activeConversation.id,
                                                          value,
                                                        ),
                                                    decoration: InputDecoration(
                                                      hintText: isUrgent.value
                                                          ? 'Nội dung cảnh báo / hội chẩn khẩn (Ctrl+Enter để gửi)'
                                                          : 'Nhập tin nhắn nội bộ (Ctrl+Enter gửi, Ctrl+V dán ảnh/tệp)',
                                                      filled: true,
                                                      fillColor: isUrgent.value
                                                          ? p.crimsonSoft
                                                          : null,
                                                      enabledBorder:
                                                          isUrgent.value
                                                          ? OutlineInputBorder(
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    8,
                                                                  ),
                                                              borderSide: BorderSide(
                                                                color: p
                                                                    .crimsonBorder,
                                                              ),
                                                            )
                                                          : null,
                                                    ),
                                                  ),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (isUploadingMedia.value)
                                        const Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        )
                                      else
                                        FilledButton.icon(
                                          onPressed: sendMessage,
                                          style: isUrgent.value
                                              ? FilledButton.styleFrom(
                                                  backgroundColor:
                                                      AppTheme.crimsonUrgent,
                                                  foregroundColor: Colors.white,
                                                )
                                              : null,
                                          icon: const Icon(
                                            Icons.send_outlined,
                                            size: 16,
                                          ),
                                          label: Text(
                                            isUrgent.value ? 'Gửi khẩn' : 'Gửi',
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
              ),
              if (activeConversation != null && canShowDrawer) ...[
                const VerticalDivider(width: 1),
                _RoomInfoDrawer(
                  conversation: activeConversation,
                  enterToSend: settings.enterToSend,
                  staffList: staffList,
                  onNotify: showChatSnack,
                ),
              ],
            ],
          );
        },
      ),
    };

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => resetIdleTimer(),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyL, control: true): () =>
              ref.read(authControllerProvider.notifier).lockWorkspace(),
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
            navTab.value = 0;
            searchFocus.requestFocus();
          },
          const SingleActivator(LogicalKeyboardKey.comma, control: true): () {
            navTab.value = 4;
          },
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
          body: Stack(
            children: [
              Row(
                children: [
                  // Fixed 72px Deep Navy (#0E2346) navigation rail
                  Container(
                    width: 72,
                    color: AppTheme.railNavy,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        const Tooltip(
                          message: 'BVDKKH-Message',
                          child: HospitalAppLogo(size: 40, radius: 10),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          width: 28,
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                        const SizedBox(height: 16),
                        _RailIcon(
                          icon: Icons.chat_bubble_outline_rounded,
                          selectedIcon: Icons.chat_bubble_rounded,
                          tooltip: 'Tin nhắn',
                          selected: navTab.value == 0,
                          onTap: () => navTab.value = 0,
                        ),
                        _RailIcon(
                          icon: Icons.apartment_outlined,
                          selectedIcon: Icons.apartment_rounded,
                          tooltip: 'Danh bạ Khoa/Phòng',
                          selected: navTab.value == 1,
                          onTap: () => navTab.value = 1,
                        ),
                        _RailIcon(
                          icon: Icons.call_outlined,
                          selectedIcon: Icons.call_rounded,
                          tooltip: 'Cuộc gọi nội bộ',
                          selected: navTab.value == 2,
                          onTap: () => navTab.value = 2,
                        ),
                        if (isAdmin)
                          _RailIcon(
                            icon: Icons.admin_panel_settings_outlined,
                            selectedIcon: Icons.admin_panel_settings_rounded,
                            tooltip: 'Quản trị & Cấp phát (IT Admin)',
                            selected: navTab.value == 3,
                            onTap: () => navTab.value = 3,
                          ),
                        const Spacer(),
                        _RailIcon(
                          icon: Icons.settings_outlined,
                          selectedIcon: Icons.settings_rounded,
                          tooltip: 'Cài đặt (Ctrl+,)',
                          selected: navTab.value == 4,
                          onTap: () => navTab.value = 4,
                        ),
                        _RailIcon(
                          icon: Icons.lock_clock_outlined,
                          selectedIcon: Icons.lock_clock,
                          tooltip: 'Khóa nhanh (Ctrl+L)',
                          selected: false,
                          onTap: () => ref
                              .read(authControllerProvider.notifier)
                              .lockWorkspace(),
                        ),
                        _RailIcon(
                          icon: Icons.logout_rounded,
                          selectedIcon: Icons.logout_rounded,
                          tooltip: 'Đăng xuất đổi ca (xóa cache)',
                          selected: false,
                          onTap: () => ref
                              .read(authControllerProvider.notifier)
                              .signOutForShiftChange(),
                        ),
                        const SizedBox(height: 12),
                        Tooltip(
                          message:
                              '${auth.user?.fullName ?? ""} (${auth.user?.employeeCode ?? ""})',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => navTab.value = 4,
                            child: StaffAvatarWidget(
                              userId: auth.user?.id ?? '',
                              fullName: auth.user?.fullName ?? 'B',
                              avatarVersion: auth.user?.avatarVersion ?? 0,
                              size: 36,
                              presence: auth.user?.presence,
                              dotBorderColor: AppTheme.railNavy,
                              backgroundColor: AppTheme.primaryBlue,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isDark) VerticalDivider(width: 1, color: p.border),
                  Expanded(
                    child: Column(
                      children: [
                        const UpdateReadyBanner(),
                        Expanded(child: bodyContent),
                      ],
                    ),
                  ),
                ],
              ),
              const IncomingCallOverlay(),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _RailIcon extends StatelessWidget {
  const _RailIcon({
    required this.icon,
    required this.selectedIcon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: IconButton(
          onPressed: onTap,
          style: IconButton.styleFrom(
            minimumSize: const Size(44, 44),
            backgroundColor: selected ? AppTheme.primaryBlue : null,
            foregroundColor: selected ? Colors.white : AppTheme.onRailMuted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          icon: Icon(selected ? selectedIcon : icon, size: 20),
        ),
      ),
    );
  }
}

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
                      Text(
                        conversation.isE2ee ? 'E2EE' : 'AES-256-GCM',
                        style: TextStyle(
                          fontSize: 12,
                          color: p.inkMuted,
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
                      Text(
                        conversation.isE2ee
                            ? 'Mã hóa đầu cuối E2EE (Phòng bí mật)'
                            : 'TLS 1.3 nội bộ • AES-256-GCM',
                        style: TextStyle(
                          fontSize: 12,
                          color: p.inkMuted,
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

class _RoomInfoDrawer extends HookConsumerWidget {
  const _RoomInfoDrawer({
    required this.conversation,
    required this.enterToSend,
    required this.staffList,
    required this.onNotify,
  });

  final Conversation conversation;
  final bool enterToSend;
  final List<StaffUser> staffList;
  final void Function(String message, {bool isError}) onNotify;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final auth = ref.watch(authControllerProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final membersState = useState<List<ConversationMemberInfo>>(const []);
    final loadingMembers = useState(false);
    final isGroupLike = conversation.type != ConversationType.direct;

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
        if (context.mounted) {
          membersState.value = list;
        }
      } catch (_) {
        if (context.mounted) membersState.value = const [];
      } finally {
        if (context.mounted) loadingMembers.value = false;
      }
    }

    useEffect(() {
      unawaited(loadMembers());
      return null;
    }, [conversation.id, auth.isLiveServerMode, auth.accessToken]);

    final myMember = membersState.value
        .where((m) => m.userId == auth.user?.id)
        .firstOrNull;
    final canRemoveOthers =
        auth.user?.role == UserRole.admin || myMember?.memberRole == 'owner';

    final typeLabel = switch (conversation.type) {
      ConversationType.department => 'Nhóm Khoa / Phòng',
      ConversationType.group => 'Nhóm hội chẩn',
      ConversationType.secretE2ee => 'Chat bí mật E2EE',
      ConversationType.direct => 'Trao đổi cá nhân',
    };

    return SizedBox(
      width: 280,
      child: ColoredBox(
        color: p.surface,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const HospitalTricolorBar(width: 48, height: 3),
            const SizedBox(height: 12),
            Text(
              conversation.title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: p.inkPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              typeLabel,
              style: TextStyle(
                fontSize: 12,
                color: p.inkSecondary,
              ),
            ),
            if (isGroupLike) ...[
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      auth.isLiveServerMode
                          ? 'Thành viên (${membersState.value.length})'
                          : 'Thành viên phòng',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: p.inkSecondary,
                      ),
                    ),
                  ),
                  if (auth.isLiveServerMode && auth.accessToken != null)
                    TextButton.icon(
                      key: const Key('drawer_add_members_btn'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () async {
                        final excluded = <String>{
                          if (auth.user != null) auth.user!.id,
                          ...membersState.value.map((m) => m.userId),
                        };
                        final picked = await showAddMembersDialog(
                          context: context,
                          staff: staffList,
                          excludedUserIds: excluded,
                        );
                        if (picked == null ||
                            picked.isEmpty ||
                            !context.mounted) {
                          return;
                        }
                        try {
                          final updated = await ref
                              .read(hospitalApiClientProvider)
                              .addConversationMembers(
                                baseUrl: prefs.lanServerUrl,
                                accessToken: auth.accessToken!,
                                conversationId: conversation.id,
                                memberIds: picked,
                              );
                          if (context.mounted) {
                            membersState.value = updated;
                          }
                          onNotify('Đã thêm ${picked.length} thành viên.');
                        } on HospitalApiException catch (err) {
                          onNotify(err.message, isError: true);
                        }
                      },
                      icon: const Icon(Icons.person_add_outlined, size: 16),
                      label: const Text('Thêm'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (!auth.isLiveServerMode)
                Text(
                  'Kết nối máy chủ LAN để thêm/xóa thành viên nhóm.',
                  style: TextStyle(fontSize: 12, color: p.inkMuted),
                )
              else if (loadingMembers.value)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else
                for (final member in membersState.value)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        StaffAvatarWidget(
                          userId: member.userId,
                          fullName: member.fullName,
                          avatarVersion: member.avatarVersion,
                          size: 28,
                          presence: member.presence,
                          borderRadius: 6,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                member.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: p.inkPrimary,
                                ),
                              ),
                              if (member.memberRole == 'owner')
                                Text(
                                  'Trưởng nhóm',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: p.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (canRemoveOthers && member.userId != auth.user?.id)
                          IconButton(
                            tooltip: 'Xóa khỏi nhóm',
                            iconSize: 16,
                            visualDensity: VisualDensity.compact,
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
                    ),
                  ),
              if (auth.isLiveServerMode && auth.user != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.crimsonInk,
                    side: BorderSide(color: p.crimsonBorder),
                  ),
                  onPressed: () async {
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
                      ref
                          .read(selectedConversationIdProvider.notifier)
                          .select('');
                      onNotify('Đã rời khỏi nhóm.');
                    } on HospitalApiException catch (err) {
                      onNotify(err.message, isError: true);
                    }
                  },
                  icon: const Icon(Icons.exit_to_app_outlined, size: 16),
                  label: const Text('Rời khỏi nhóm'),
                ),
              ],
            ],
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 16),
            Text(
              'Bảo mật kênh',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.inkSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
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
                        fontSize: 12,
                        color: p.inkPrimary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Phím tắt máy tính',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.inkSecondary,
              ),
            ),
            const SizedBox(height: 12),
            const _ShortcutRow(label: 'Tìm tin nhắn', shortcut: 'Ctrl+K'),
            const SizedBox(height: 8),
            const _ShortcutRow(label: 'Cài đặt ứng dụng', shortcut: 'Ctrl+,'),
            const SizedBox(height: 8),
            const _ShortcutRow(label: 'Khóa nhanh màn hình', shortcut: 'Ctrl+L'),
            const SizedBox(height: 8),
            _ShortcutRow(
              label: 'Gửi tin nhắn',
              shortcut: enterToSend ? 'Enter' : 'Ctrl+Enter',
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.label, required this.shortcut});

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
          return ListView.builder(
            controller: scrollController,
            padding: const EdgeInsets.all(24),
            itemCount: messages.length,
            itemBuilder: (_, index) {
              final msg = messages[index];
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
