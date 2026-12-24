import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hospital_brand_widgets.dart';
import '../../../data/remote/hospital_api_client.dart';
import '../../../domain/models/call_models.dart';
import '../../../domain/models/conversation.dart';
import '../../../domain/models/department.dart';
import '../../../domain/models/staff_user.dart';
import '../../admin/presentation/department_editor_dialog.dart';
import '../../admin/providers/admin_providers.dart';
import '../../auth/providers/auth_providers.dart';
import '../../call/providers/call_providers.dart';
import '../../chat/providers/chat_providers.dart';
import '../providers/org_providers.dart';

class _DeptTreeNode {
  const _DeptTreeNode(this.department, this.depth);

  final Department department;
  final int depth;
}

List<_DeptTreeNode> _buildDepartmentTree(List<Department> departments) {
  final ids = departments.map((d) => d.id).toSet();
  final byParent = <String?, List<Department>>{};
  for (final d in departments) {
    final parent = d.parentId != null && ids.contains(d.parentId)
        ? d.parentId
        : null;
    byParent.putIfAbsent(parent, () => []).add(d);
  }
  for (final list in byParent.values) {
    list.sort((a, b) {
      final order = a.sortOrder.compareTo(b.sortOrder);
      return order != 0 ? order : a.name.compareTo(b.name);
    });
  }

  final out = <_DeptTreeNode>[];
  final visited = <String>{};
  void dfs(String? parentId, int depth) {
    final children = byParent[parentId];
    if (children == null) return;
    for (final child in children) {
      if (!visited.add(child.id)) continue;
      out.add(_DeptTreeNode(child, depth));
      dfs(child.id, depth + 1);
    }
  }

  dfs(null, 0);
  return out;
}

IconData _unitTypeIcon(DepartmentUnitType type) => switch (type) {
  DepartmentUnitType.board => Icons.account_balance_outlined,
  DepartmentUnitType.khoa => Icons.local_hospital_outlined,
  DepartmentUnitType.phong => Icons.corporate_fare_outlined,
  DepartmentUnitType.trungTam => Icons.hub_outlined,
  DepartmentUnitType.toTruc => Icons.groups_outlined,
};

class OrgDirectoryScreen extends HookConsumerWidget {
  const OrgDirectoryScreen({super.key, required this.onOpenChat});

  final VoidCallback onOpenChat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final departments =
        ref.watch(departmentsProvider).value ?? const <Department>[];
    final staff = ref.watch(staffDirectoryProvider).value ?? const <StaffUser>[];
    final selectedDeptId = ref.watch(selectedDepartmentFilterProvider);
    final queryController = useTextEditingController();
    final query = useState('');
    final unitFilter = useState<DepartmentUnitType?>(null);
    final onlineOnly = useState(false);
    final rustCore = ref.watch(rustCoreServiceProvider);

    final visibleDeptNodes = _buildDepartmentTree(departments).where((node) {
      if (unitFilter.value == null) return true;
      return node.department.unitType == unitFilter.value;
    }).toList();

    final normalizedQuery = rustCore.normalizeVietnameseForSearch(query.value);
    final filteredStaff = staff.where((s) {
      if (selectedDeptId != null && s.departmentId != selectedDeptId) {
        return false;
      }
      if (onlineOnly.value && s.presence == PresenceStatus.offline) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;
      final hay = rustCore.normalizeVietnameseForSearch(
        '${s.fullName} ${s.employeeCode} ${s.title} ${s.positionName}',
      );
      return hay.contains(normalizedQuery);
    }).toList();

    final p = context.palette;
    final currentUser = ref.watch(authControllerProvider).user;
    final canManageDepts =
        currentUser?.hasPermission(AppPermission.manageDepartments) ?? false;
    final onlineCount = staff
        .where((s) => s.presence != PresenceStatus.offline)
        .length;

    void notify(String message, {bool isError = false}) {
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

    Future<List<Department>> loadLatestDepts() async {
      final auth = ref.read(authControllerProvider);
      if (auth.isLiveServerMode) {
        await ref.read(adminDepartmentsProvider.notifier).refreshFromServer();
        return ref.read(adminDepartmentsProvider);
      }
      return departments;
    }

    Future<void> openDirectChat(StaffUser person) async {
      final authNow = ref.read(authControllerProvider);
      if (authNow.user != null && person.id == authNow.user!.id) {
        return;
      }
      final repo = ref.read(chatRepositoryProvider);
      final existing = await repo.findDirectConversationByPeer(
        person.id,
        fallbackTitle: person.fullName,
      );
      String convId;
      if (existing != null) {
        convId = existing.id;
      } else if (authNow.isLiveServerMode && authNow.accessToken != null) {
        final prefs = ref.read(appPreferencesProvider);
        try {
          final created = await ref
              .read(hospitalApiClientProvider)
              .createConversation(
                baseUrl: prefs.lanServerUrl,
                accessToken: authNow.accessToken!,
                convType: ConversationType.direct,
                title: person.fullName,
                memberIds: [person.id],
                departmentId: person.departmentId,
              );
          await repo.upsertServerConversation(created);
          convId = created.id;
        } on HospitalApiException catch (err) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err.message)),
          );
          return;
        }
      } else {
        convId = await repo.createLocalConversation(
          type: ConversationType.direct,
          title: person.fullName,
          departmentId: person.departmentId,
          peerUserId: person.id,
          currentUserId: authNow.user?.id,
        );
      }
      if (!context.mounted) return;
      ref.read(selectedConversationIdProvider.notifier).select(convId);
      onOpenChat();
    }

    Future<void> showStaffContextMenu(
      TapDownDetails details,
      StaffUser person,
      bool isSelf,
    ) async {
      final pos = details.globalPosition;
      final action = await showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
        items: [
          if (!isSelf) ...const [
            PopupMenuItem(
              value: 'chat',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.chat_outlined, size: 18),
                title: Text('Nhắn tin'),
              ),
            ),
            PopupMenuItem(
              value: 'audio',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.call_outlined, size: 18),
                title: Text('Gọi thoại'),
              ),
            ),
            PopupMenuItem(
              value: 'video',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.videocam_outlined, size: 18),
                title: Text('Gọi video'),
              ),
            ),
            PopupMenuDivider(),
          ],
          const PopupMenuItem(
            value: 'copy_code',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.badge_outlined, size: 18),
              title: Text('Sao chép mã nhân viên'),
            ),
          ),
          const PopupMenuItem(
            value: 'copy_name',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.content_copy_outlined, size: 18),
              title: Text('Sao chép họ và tên'),
            ),
          ),
        ],
      );
      if (action == null || !context.mounted) return;
      switch (action) {
        case 'chat':
          await openDirectChat(person);
        case 'audio':
          ref.read(callControllerProvider.notifier).startCall(
            conversationId: 'direct-${person.id}',
            peerName: person.fullName,
            mediaType: CallMediaType.audio,
          );
        case 'video':
          ref.read(callControllerProvider.notifier).startCall(
            conversationId: 'direct-${person.id}',
            peerName: person.fullName,
            mediaType: CallMediaType.video,
          );
        case 'copy_code':
          await Clipboard.setData(ClipboardData(text: person.employeeCode));
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Đã sao chép mã ${person.employeeCode}.')),
          );
        case 'copy_name':
          await Clipboard.setData(ClipboardData(text: person.fullName));
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã sao chép họ và tên.')),
          );
      }
    }

    return Row(
      children: [
        // Left Department Hierarchy pane (320px — matches Chat pane)
        SizedBox(
          width: 320,
          child: Material(
            color: p.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Sơ đồ Khoa / Phòng',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: p.inkPrimary,
                          ),
                        ),
                      ),
                      if (canManageDepts)
                        IconButton(
                          tooltip: 'Thêm Khoa / Phòng / Trung tâm',
                          onPressed: () async {
                            final allDepts = await loadLatestDepts();
                            if (!context.mounted) return;
                            await showDepartmentEditorDialog(
                              context,
                              ref,
                              departments: allDepts,
                              onNotify: notify,
                            );
                          },
                          icon: Icon(
                            Icons.add_business_outlined,
                            size: 18,
                            color: p.primary,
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
                        selected: unitFilter.value == null,
                        onTap: () => unitFilter.value = null,
                      ),
                      const SizedBox(width: 8),
                      for (final t in const [
                        DepartmentUnitType.khoa,
                        DepartmentUnitType.phong,
                        DepartmentUnitType.trungTam,
                      ]) ...[
                        HospitalFilterChip(
                          label: t.label,
                          selected: unitFilter.value == t,
                          onTap: () => unitFilter.value = t,
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  selected: selectedDeptId == null,
                  selectedTileColor: p.primarySoft,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: Icon(
                    Icons.domain_outlined,
                    size: 18,
                    color: selectedDeptId == null ? p.primary : p.inkSecondary,
                  ),
                  title: Text(
                    'Toàn bệnh viện',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: p.inkPrimary,
                    ),
                  ),
                  trailing: Text(
                    '${staff.length}',
                    style: AppTheme.tabular(
                      TextStyle(
                        fontSize: 12,
                        color: p.inkMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  onTap: () => ref
                      .read(selectedDepartmentFilterProvider.notifier)
                      .select(null),
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: visibleDeptNodes.length,
                    itemBuilder: (_, index) {
                      final node = visibleDeptNodes[index];
                      final dept = node.department;
                      final count = staff
                          .where((s) => s.departmentId == dept.id)
                          .length;
                      final leftPad = 16.0 + (node.depth * 16.0);
                      final isSelected = selectedDeptId == dept.id;
                      return ListTile(
                        contentPadding: EdgeInsets.fromLTRB(leftPad, 0, 16, 0),
                        selected: isSelected,
                        selectedTileColor: p.primarySoft,
                        leading: Icon(
                          _unitTypeIcon(dept.unitType),
                          size: 18,
                          color: isSelected ? p.primary : p.inkSecondary,
                        ),
                        title: Text(
                          dept.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: p.inkPrimary,
                          ),
                        ),
                        subtitle: Text(
                          '${dept.unitType.label} • Mã: ${dept.code}',
                          style: AppTheme.tabular(
                            TextStyle(
                              fontSize: 12,
                              color: p.inkMuted,
                            ),
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$count',
                              style: AppTheme.tabular(
                                TextStyle(
                                  fontSize: 12,
                                  color: p.inkMuted,
                                ),
                              ),
                            ),
                            if (canManageDepts)
                              PopupMenuButton<String>(
                                tooltip: 'Quản lý đơn vị',
                                iconSize: 16,
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  Icons.more_vert_outlined,
                                  size: 16,
                                  color: p.inkMuted,
                                ),
                                onSelected: (action) async {
                                  final allDepts = await loadLatestDepts();
                                  if (!context.mounted) return;
                                  if (action == 'edit') {
                                    await showDepartmentEditorDialog(
                                      context,
                                      ref,
                                      existing: dept,
                                      departments: allDepts,
                                      onNotify: notify,
                                    );
                                  } else if (action == 'delete') {
                                    await confirmAndDeleteDepartment(
                                      context,
                                      ref,
                                      department: dept,
                                      onNotify: notify,
                                    );
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Sửa đơn vị'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Xóa đơn vị'),
                                  ),
                                ],
                              ),
                          ],
                        ),
                        onTap: () => ref
                            .read(selectedDepartmentFilterProvider.notifier)
                            .select(dept.id),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        // Right Staff list pane
        Expanded(
          child: ColoredBox(
            color: p.canvas,
            child: Column(
              children: [
                HospitalPageHeader(
                  title: 'Danh bạ nhân viên nội bộ',
                  subtitle: 'Trực tuyến: $onlineCount / ${staff.length}',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HospitalFilterChip(
                        label: 'Chỉ trực tuyến',
                        selected: onlineOnly.value,
                        dotColor: p.leafGreenDot,
                        onTap: () => onlineOnly.value = !onlineOnly.value,
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 260,
                        child: TextField(
                          controller: queryController,
                          onChanged: (v) => query.value = v,
                          decoration: const InputDecoration(
                            hintText: 'Tìm tên, mã NV, chức vụ',
                            prefixIcon: Icon(Icons.search_outlined, size: 18),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: filteredStaff.isEmpty
                      ? Center(
                          child: Text(
                            'Không tìm thấy nhân viên phù hợp',
                            style: TextStyle(color: p.inkMuted, fontSize: 13),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(24),
                          itemCount: filteredStaff.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final person = filteredStaff[index];
                            final isSelf = auth.user != null &&
                                (person.id == auth.user!.id ||
                                    person.employeeCode.toUpperCase() ==
                                        auth.user!.employeeCode.toUpperCase());
                            return GestureDetector(
                              onSecondaryTapDown: (details) =>
                                  showStaffContextMenu(details, person, isSelf),
                              child: Card(
                              elevation: 0,
                              margin: EdgeInsets.zero,
                              color: p.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: p.border),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    StaffAvatarWidget(
                                      userId: person.id,
                                      fullName: person.fullName,
                                      avatarVersion: person.avatarVersion,
                                      size: 40,
                                      presence: person.presence,
                                      dotBorderColor: p.surface,
                                      borderRadius: 8,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  person.fullName,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: p.inkPrimary,
                                                  ),
                                                ),
                                              ),
                                              if (person
                                                  .positionName
                                                  .isNotEmpty) ...[
                                                const SizedBox(width: 8),
                                                HospitalMetaTag(
                                                  label: person.positionName,
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${person.employeeCode} • ${person.title}',
                                            style: AppTheme.tabular(
                                              TextStyle(
                                                fontSize: 12,
                                                color: p.inkSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    ShiftPresenceBadge(person.presence),
                                    const SizedBox(width: 16),
                                    if (isSelf)
                                      HospitalMetaTag(
                                        label: 'Tài khoản của bạn',
                                        backgroundColor: p.surfaceSubtle,
                                        foregroundColor: p.inkSecondary,
                                        borderColor: p.border,
                                      )
                                    else ...[
                                      OutlinedButton.icon(
                                        onPressed: () => openDirectChat(person),
                                        icon: const Icon(
                                          Icons.chat_outlined,
                                          size: 16,
                                        ),
                                        label: const Text('Nhắn tin'),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton.outlined(
                                        tooltip: 'Gọi nội bộ (LiveKit LAN)',
                                        onPressed: () {
                                          ref
                                              .read(
                                                callControllerProvider.notifier,
                                              )
                                              .startCall(
                                                conversationId:
                                                    'direct-${person.id}',
                                                peerName: person.fullName,
                                                mediaType: CallMediaType.audio,
                                              );
                                        },
                                        icon: const Icon(
                                          Icons.call_outlined,
                                          size: 18,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
