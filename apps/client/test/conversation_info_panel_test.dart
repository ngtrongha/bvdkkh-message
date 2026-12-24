import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hospital_chat/core/theme/app_theme.dart';
import 'package:hospital_chat/data/local/preferences/app_preferences.dart';
import 'package:hospital_chat/domain/models/conversation.dart';
import 'package:hospital_chat/domain/models/message.dart';
import 'package:hospital_chat/domain/models/staff_user.dart';
import 'package:hospital_chat/features/chat/presentation/conversation_info_panel.dart';
import 'package:hospital_chat/features/chat/providers/chat_providers.dart';

void main() {
  final samplePeer = StaffUser(
    id: 'peer-1',
    employeeCode: 'BS0012',
    fullName: 'Phan Kim Ngân',
    title: 'Điều dưỡng',
    departmentId: 'dept-cc',
    role: UserRole.nurse,
    presence: PresenceStatus.online,
  );

  List<ChatMessage> sampleMessages(String convId) => [
    ChatMessage(
      id: 'm1',
      conversationId: convId,
      clientMsgId: 'c1',
      senderId: 'peer-1',
      senderName: 'Phan Kim Ngân',
      seqId: 1,
      body: const MessageBody.image(
        fileName: 'xquang_01.png',
        sizeBytes: 39900,
      ),
      status: DeliveryStatus.seen,
      createdAt: DateTime.now(),
    ),
    ChatMessage(
      id: 'm2',
      conversationId: convId,
      clientMsgId: 'c2',
      senderId: 'peer-1',
      senderName: 'Phan Kim Ngân',
      seqId: 2,
      body: const MessageBody.file(
        fileName: 'bao_cao_tuan_3.pdf',
        mimeType: 'application/pdf',
        sizeBytes: 705000,
      ),
      status: DeliveryStatus.seen,
      createdAt: DateTime.now(),
    ),
    ChatMessage(
      id: 'm3',
      conversationId: convId,
      clientMsgId: 'c3',
      senderId: 'peer-1',
      senderName: 'Phan Kim Ngân',
      seqId: 3,
      body: const MessageBody.text(
        text: 'Xem hướng dẫn tại https://chat.bvdkkh.local/huong-dan.',
      ),
      status: DeliveryStatus.seen,
      createdAt: DateTime.now(),
    ),
    ChatMessage(
      id: 'm4',
      conversationId: convId,
      clientMsgId: 'c4',
      senderId: 'peer-1',
      senderName: 'Phan Kim Ngân',
      seqId: 4,
      body: const MessageBody.urgentAlert(
        text: 'Bệnh nhân phòng 302 cần hội chẩn gấp',
      ),
      isUrgent: true,
      status: DeliveryStatus.seen,
      createdAt: DateTime.now(),
    ),
  ];

  testWidgets('Direct chat renders Zalo-style info panel, mute persists, and opens storage view', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = MemoryAppPreferences();
    const conv = Conversation(
      id: 'conv-direct-1',
      type: ConversationType.direct,
      title: 'Phan Kim Ngân',
      peerUserId: 'peer-1',
    );

    String? createdGroupPeer;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appPreferencesProvider.overrideWithValue(prefs),
          messagesProvider('conv-direct-1').overrideWith(
            (_) => Stream.value(sampleMessages('conv-direct-1')),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Row(
              children: [
                ConversationInfoPanel(
                  conversation: conv,
                  enterToSend: true,
                  staffList: [samplePeer],
                  onNotify: (_, {isError = false}) {},
                  onFocusSearch: () {},
                  onCreateGroupWithPeer: (peerId) async {
                    createdGroupPeer = peerId;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Thông tin hội thoại'), findsOneWidget);
    expect(find.text('Tắt thông báo'), findsOneWidget);
    expect(find.text('Ghim hội thoại'), findsOneWidget);
    expect(find.text('Tạo nhóm trò chuyện'), findsOneWidget);
    expect(find.text('Ảnh/Video'), findsOneWidget);
    expect(find.text('File'), findsOneWidget);
    expect(find.text('bao_cao_tuan_3.pdf'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('Link'), findsOneWidget);
    expect(find.text('chat.bvdkkh.local'), findsOneWidget);

    // Toggle mute persists in preferences
    await tester.tap(find.byKey(const Key('info_panel_mute_btn')));
    await tester.pumpAndSettle();
    expect(prefs.isConversationMuted('conv-direct-1'), isTrue);
    expect(find.text('Bật thông báo'), findsOneWidget);

    // Create group callback passes peer ID
    await tester.tap(find.byKey(const Key('info_panel_create_group_btn')));
    await tester.pumpAndSettle();
    expect(createdGroupPeer, 'peer-1');

    // Open storage sub-view via "Xem tất cả" on Files
    await tester.ensureVisible(find.byKey(const Key('info_panel_view_all_files_btn')));
    await tester.tap(find.byKey(const Key('info_panel_view_all_files_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Kho lưu trữ'), findsOneWidget);
    expect(find.text('bao_cao_tuan_3.pdf'), findsOneWidget);

    // Back returns to main view
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    expect(find.text('Thông tin hội thoại'), findsOneWidget);
  });

  testWidgets('Group chat renders Zalo-style group info, board, and members sub-view', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = MemoryAppPreferences();
    const conv = Conversation(
      id: 'conv-group-1',
      type: ConversationType.group,
      title: 'Trực Cấp Cứu',
    );
    var searchFocused = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appPreferencesProvider.overrideWithValue(prefs),
          messagesProvider('conv-group-1').overrideWith(
            (_) => Stream.value(sampleMessages('conv-group-1')),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Row(
              children: [
                ConversationInfoPanel(
                  conversation: conv,
                  enterToSend: true,
                  staffList: [samplePeer],
                  onNotify: (_, {isError = false}) {},
                  onFocusSearch: () => searchFocused = true,
                  onCreateGroupWithPeer: (_) async {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Thông tin nhóm'), findsOneWidget);
    expect(find.text('Thêm thành viên'), findsOneWidget);
    expect(find.text('Tìm tin nhắn'), findsOneWidget);
    expect(find.text('Thành viên nhóm'), findsOneWidget);
    expect(find.text('Bảng tin nhóm'), findsOneWidget);
    expect(find.text('Tin nhắn khẩn (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('info_panel_search_btn')));
    expect(searchFocused, isTrue);

    await tester.tap(find.text('Tin nhắn khẩn (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Bệnh nhân phòng 302 cần hội chẩn gấp'), findsOneWidget);
  });
}
