import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/services/avatar_picker_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hospital_brand_widgets.dart';
import '../../../data/remote/hospital_api_client.dart';
import '../../../domain/models/admin_models.dart';
import '../../../domain/models/department.dart';
import '../../../domain/models/message_media_codec.dart';
import '../../../domain/models/staff_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../../chat/providers/chat_providers.dart';
import '../../profile/providers/avatar_providers.dart';
import '../providers/admin_providers.dart';
import 'audit_log_tab.dart';
import 'department_editor_dialog.dart';

class _AdminDeptNode {
  const _AdminDeptNode(this.department, this.depth);

  final Department department;
  final int depth;
}

List<_AdminDeptNode> _buildDeptTree(List<Department> departments) {
  final ids = departments.map((d) => d.id).toSet();
  final byParent = <String?, List<Department>>{};
  for (final d in departments) {
    final parent =
        d.parentId != null && ids.contains(d.parentId) ? d.parentId : null;
    byParent.putIfAbsent(parent, () => []).add(d);
  }
  for (final list in byParent.values) {
    list.sort((a, b) {
      final order = a.sortOrder.compareTo(b.sortOrder);
      return order != 0 ? order : a.name.compareTo(b.name);
    });
  }
  final out = <_AdminDeptNode>[];
  final visited = <String>{};
  void dfs(String? parentId, int depth) {
    final children = byParent[parentId];
    if (children == null) return;
    for (final child in children) {
      if (!visited.add(child.id)) continue;
      out.add(_AdminDeptNode(child, depth));
      dfs(child.id, depth + 1);
    }
  }

  dfs(null, 0);
  return out;
}

enum _AdminTab { users, departments, positions, auditLogs }

/// Opens the Admin dialog to adjust a staff account's My Document storage quota.
Future<int?> showAdminStorageQuotaDialog({
  required BuildContext context,
  required AdminStaffEntry user,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _AdminStorageQuotaDialog(user: user),
  );
}

class _AdminStorageQuotaDialog extends HookWidget {
  const _AdminStorageQuotaDialog({required this.user});

  final AdminStaffEntry user;

  @override
  Widget build(BuildContext context) {
    const presetsMb = <int>[100, 250, 500, 1024, 2048, 5120];
    final currentMb = (user.storageQuotaBytes / (1024 * 1024)).round();
    final controller = useTextEditingController(text: '$currentMb');
    final inputText = useState('$currentMb');
    final errorText = useState<String?>(null);

    final p = context.palette;
    final parsedMb = int.tryParse(inputText.value.trim()) ?? -1;
    final newBytes = parsedMb >= 0 ? parsedMb * 1024 * 1024 : -1;
    final belowUsed = newBytes >= 0 && newBytes < user.storageUsedBytes;

    return AlertDialog(
      title: Text('Cấu hình dung lượng (${user.employeeCode})'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              user.fullName,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: p.inkPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Đang sử dụng: ${MessageMediaCodec.formatBytes(user.storageUsedBytes)} / ${MessageMediaCodec.formatBytes(user.storageQuotaBytes)}',
              style: AppTheme.tabular(
                TextStyle(fontSize: 12, color: p.inkSecondary),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Chọn nhanh hạn mức',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: p.inkSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mb in presetsMb)
                  ChoiceChip(
                    label: Text(
                      mb >= 1024 ? '${mb ~/ 1024} GB' : '$mb MB',
                      style: AppTheme.tabular(const TextStyle(fontSize: 12)),
                    ),
                    selected: parsedMb == mb,
                    onSelected: (_) {
                      controller.text = '$mb';
                      inputText.value = '$mb';
                      errorText.value = null;
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (v) {
                inputText.value = v;
                errorText.value = null;
              },
              decoration: InputDecoration(
                labelText: 'Hạn mức tùy chỉnh (MB)',
                helperText: 'Mặc định 100 MB, tối đa 102400 MB (100 GB)',
                errorText: errorText.value,
              ),
            ),
            if (belowUsed) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.amberSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.amberBorder),
                ),
                child: Text(
                  'Hạn mức mới thấp hơn mức đang dùng. Tệp cũ sẽ được giữ nguyên, tài khoản chỉ bị chặn tải thêm tệp mới.',
                  style: TextStyle(fontSize: 12, color: p.amberInk),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () {
            final mb = int.tryParse(controller.text.trim());
            if (mb == null || mb < 0 || mb > 102400) {
              errorText.value = 'Vui lòng nhập số MB từ 0 đến 102400.';
              return;
            }
            Navigator.of(context).pop(mb * 1024 * 1024);
          },
          child: const Text('Lưu hạn mức'),
        ),
      ],
    );
  }
}

class AdminProvisioningScreen extends HookConsumerWidget {
  const AdminProvisioningScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final currentUser = auth.user;
    final canManageUsers =
        currentUser?.hasPermission(AppPermission.manageUsers) ?? false;
    final canManageDepts =
        currentUser?.hasPermission(AppPermission.manageDepartments) ?? false;
    final canManagePositions =
        currentUser?.hasPermission(AppPermission.managePositions) ?? false;
    final canViewAudit =
        currentUser?.hasPermission(AppPermission.viewAuditLogs) ?? false;

    useEffect(() {
      if (auth.isLiveServerMode && auth.accessToken != null) {
        Future.microtask(() {
          if (canManageDepts || canManageUsers || canManagePositions) {
            ref.read(adminDepartmentsProvider.notifier).refreshFromServer();
          }
          if (canManagePositions || canManageUsers) {
            ref.read(adminPositionsProvider.notifier).refreshFromServer();
          }
          if (canManageUsers) {
            ref.read(adminUsersProvider.notifier).refreshFromServer();
          }
          if (canViewAudit) {
            ref.read(auditLogsProvider.notifier).refreshFromServer();
          }
        });
      }
      return null;
    }, [auth.isLiveServerMode, auth.accessToken]);

    final availableTabs = <_AdminTab>[
      if (canManageUsers) _AdminTab.users,
      if (canManageDepts) _AdminTab.departments,
      if (canManagePositions) _AdminTab.positions,
      if (canViewAudit) _AdminTab.auditLogs,
    ];
    final effectiveTabs =
        availableTabs.isEmpty ? const [_AdminTab.users] : availableTabs;

    final selectedTab = useState<_AdminTab>(effectiveTabs.first);
    final activeTab = effectiveTabs.contains(selectedTab.value)
        ? selectedTab.value
        : effectiveTabs.first;

    final users = ref.watch(adminUsersProvider);
    final departments = ref.watch(adminDepartmentsProvider);
    final positions = ref.watch(adminPositionsProvider);
    final deptUnitFilter = useState<DepartmentUnitType?>(null);

    final p = context.palette;
    final totalDevices = users.fold<int>(0, (sum, u) => sum + u.activeDevices);
    final pendingCount = users
        .where((u) => u.status == AccountStatus.pendingActivation)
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

    Future<void> showActivationCodeDialog(ProvisionResult result) async {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Đã cấp phát tài khoản'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mã nhân viên: ${result.employeeCode}',
                style: AppTheme.tabular(
                  TextStyle(fontSize: 14, color: p.inkPrimary),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.leafGreenSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.leafGreenBorder),
                ),
                child: SelectableText(
                  result.activationCode,
                  textAlign: TextAlign.center,
                  style: AppTheme.tabular(
                    TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2,
                      color: p.inkPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Mã kích hoạt chỉ sử dụng một lần và hết hạn sau 24 giờ',
                style: TextStyle(fontSize: 12, color: p.inkSecondary),
              ),
            ],
          ),
          actions: [
            FilledButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: result.activationCode));
                Navigator.of(ctx).pop();
              },
              icon: const Icon(Icons.copy_outlined, size: 16),
              label: const Text('Sao chép & đóng'),
            ),
          ],
        ),
      );
    }

    Future<void> showUserDialog({AdminStaffEntry? existing}) async {
      final empController =
          TextEditingController(text: existing?.employeeCode ?? '');
      final nameController =
          TextEditingController(text: existing?.fullName ?? '');
      final titleController = TextEditingController(
        text: existing?.title ?? 'Bác sĩ điều trị',
      );
      final quotaMbController = TextEditingController(
        text: existing == null
            ? '100'
            : '${(existing.storageQuotaBytes / (1024 * 1024)).round()}',
      );
      var selectedRole = existing?.role ?? UserRole.doctor;
      var selectedDept = departments.isNotEmpty
          ? departments.firstWhere(
              (d) => d.id == existing?.departmentId,
              orElse: () => departments.first,
            )
          : const Department(id: 'dept-cc', code: 'CC', name: 'Khoa Cấp cứu');
      var selectedPosId = existing?.positionId;
      if (selectedPosId == null ||
          !positions.any((p) => p.id == selectedPosId)) {
        selectedPosId = positions.isNotEmpty ? positions.first.id : null;
      }
      var didUpdate = false;
      var scopeOverride = existing?.visibilityScopeOverride;
      final selectedVisibleDeptIds = <String>{
        ...?existing?.visibleDepartmentIdsOverride,
      };
      String? errorText;

      final result = await showDialog<ProvisionResult?>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setState) {
            final currentPos = positions
                .where((p) => p.id == selectedPosId)
                .firstOrNull;
            return AlertDialog(
              title: Text(
                existing == null
                    ? 'Cấp phát tài khoản nhân viên mới'
                    : 'Chỉnh sửa nhân viên (${existing.employeeCode})',
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (existing == null) ...[
                        TextField(
                          controller: empController,
                          decoration: const InputDecoration(
                            labelText: 'Mã nhân viên',
                            hintText: 'VD: BS0199',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: quotaMbController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Hạn mức tài liệu (MB)',
                            hintText: 'Mặc định: 100',
                          ),
                        ),
                        const SizedBox(height: 12),
                      ] else ...[
                        Row(
                          children: [
                            StaffAvatarWidget(
                              userId: existing.id,
                              fullName: existing.fullName,
                              avatarVersion: existing.avatarVersion,
                              size: 48,
                              borderRadius: 12,
                            ),
                            const SizedBox(width: 12),
                            if (auth.isLiveServerMode &&
                                auth.accessToken != null) ...[
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final picked = await ref
                                      .read(avatarPickerServiceProvider)
                                      .pickImage();
                                  if (picked == null) return;
                                  try {
                                    final prefs = ref.read(
                                      appPreferencesProvider,
                                    );
                                    final res = await ref
                                        .read(hospitalApiClientProvider)
                                        .adminUploadUserAvatar(
                                          baseUrl: prefs.lanServerUrl,
                                          accessToken: auth.accessToken!,
                                          userId: existing.id,
                                          filename: picked.filename,
                                          bytes: picked.bytes,
                                        );
                                    ref
                                        .read(avatarCacheProvider.notifier)
                                        .setBytes(
                                          existing.id,
                                          res.avatarVersion,
                                          picked.bytes,
                                        );
                                    await ref
                                        .read(adminUsersProvider.notifier)
                                        .refreshFromServer();
                                    notify('Đã cập nhật ảnh đại diện.');
                                  } on HospitalApiException catch (err) {
                                    notify(err.message, isError: true);
                                  }
                                },
                                icon: const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 16,
                                ),
                                label: const Text('Đổi ảnh'),
                              ),
                              if (existing.avatarVersion > 0) ...[
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: () async {
                                    try {
                                      final prefs = ref.read(
                                        appPreferencesProvider,
                                      );
                                      await ref
                                          .read(hospitalApiClientProvider)
                                          .adminDeleteUserAvatar(
                                            baseUrl: prefs.lanServerUrl,
                                            accessToken: auth.accessToken!,
                                            userId: existing.id,
                                          );
                                      ref
                                          .read(avatarCacheProvider.notifier)
                                          .evictUser(existing.id);
                                      await ref
                                          .read(adminUsersProvider.notifier)
                                          .refreshFromServer();
                                      notify('Đã xóa ảnh đại diện.');
                                    } on HospitalApiException catch (err) {
                                      notify(err.message, isError: true);
                                    }
                                  },
                                  child: Text(
                                    'Xóa ảnh',
                                    style: TextStyle(color: p.crimsonInk),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Họ và tên',
                          hintText: 'VD: BS. Nguyễn Văn An',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: titleController,
                        decoration:
                            const InputDecoration(labelText: 'Chức danh'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<UserRole>(
                        initialValue: selectedRole,
                        decoration: const InputDecoration(
                          labelText: 'Vai trò hệ thống',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: UserRole.doctor,
                            child: Text('Bác sĩ'),
                          ),
                          DropdownMenuItem(
                            value: UserRole.nurse,
                            child: Text('Điều dưỡng'),
                          ),
                          DropdownMenuItem(
                            value: UserRole.departmentHead,
                            child: Text('Trưởng/Phó khoa'),
                          ),
                          DropdownMenuItem(
                            value: UserRole.staff,
                            child: Text('Nhân viên hành chính'),
                          ),
                          DropdownMenuItem(
                            value: UserRole.admin,
                            child: Text('Quản trị viên CNTT'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => selectedRole = v);
                        },
                      ),
                      if (positions.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: selectedPosId,
                          decoration: const InputDecoration(
                            labelText: 'Chức vụ & phân quyền',
                          ),
                          items: [
                            for (final p in positions)
                              DropdownMenuItem(
                                value: p.id,
                                child: Text('${p.name} (${p.code})'),
                              ),
                          ],
                          onChanged: (v) {
                            setState(() => selectedPosId = v);
                          },
                        ),
                      ],
                      if (departments.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<Department>(
                          initialValue: selectedDept,
                          decoration: const InputDecoration(
                            labelText: 'Khoa / Phòng / Trung tâm',
                          ),
                          items: [
                            for (final d in departments)
                              DropdownMenuItem(
                                value: d,
                                child: Text('${d.name} (${d.unitType.label})'),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => selectedDept = v);
                          },
                        ),
                      ],
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<VisibilityScope?>(
                        initialValue: scopeOverride,
                        decoration: InputDecoration(
                          labelText: 'Ghi đè phạm vi hiển thị người dùng',
                          helperText: currentPos != null
                              ? 'Mặc định theo chức vụ: ${currentPos.defaultVisibilityScope.label}'
                              : null,
                        ),
                        items: [
                          const DropdownMenuItem<VisibilityScope?>(
                            value: null,
                            child: Text('Theo mặc định của chức vụ'),
                          ),
                          for (final scope in VisibilityScope.values)
                            DropdownMenuItem<VisibilityScope?>(
                              value: scope,
                              child: Text(scope.label),
                            ),
                        ],
                        onChanged: (v) => setState(() => scopeOverride = v),
                      ),
                      if (scopeOverride ==
                          VisibilityScope.selectedDepartments) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Chọn các Khoa / Phòng / Trung tâm được phép xem',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: p.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          constraints: const BoxConstraints(maxHeight: 160),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: p.border),
                          ),
                          child: ListView(
                            shrinkWrap: true,
                            children: [
                              for (final d in departments)
                                CheckboxListTile(
                                  dense: true,
                                  value: selectedVisibleDeptIds.contains(d.id),
                                  title: Text(
                                    '${d.name} (${d.unitType.label})',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: p.inkPrimary,
                                    ),
                                  ),
                                  onChanged: (checked) {
                                    setState(() {
                                      if (checked == true) {
                                        selectedVisibleDeptIds.add(d.id);
                                      } else {
                                        selectedVisibleDeptIds.remove(d.id);
                                      }
                                    });
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (errorText != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          errorText!,
                          style: TextStyle(
                            color: p.crimsonInk,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () async {
                    if ((existing == null &&
                            empController.text.trim().isEmpty) ||
                        nameController.text.trim().isEmpty) {
                      setState(
                        () => errorText = 'Vui lòng nhập đầy đủ mã NV và họ tên.',
                      );
                      return;
                    }
                    try {
                      final posName = currentPos?.name ?? '';
                      final overrideIds = scopeOverride ==
                              VisibilityScope.selectedDepartments
                          ? selectedVisibleDeptIds.toList()
                          : null;
                      if (existing == null) {
                        final quotaMb =
                            int.tryParse(quotaMbController.text.trim()) ?? 100;
                        final created = await ref
                            .read(adminUsersProvider.notifier)
                            .provisionUser(
                              employeeCode: empController.text,
                              fullName: nameController.text,
                              title: titleController.text,
                              departmentId: selectedDept.id,
                              departmentName: selectedDept.name,
                              role: selectedRole,
                              positionId: selectedPosId,
                              positionName: posName,
                              visibilityScopeOverride: scopeOverride,
                              visibleDepartmentIdsOverride: overrideIds,
                              storageQuotaBytes: quotaMb
                                  .clamp(0, 102400) *
                                  1024 *
                                  1024,
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop(created);
                      } else {
                        await ref
                            .read(adminUsersProvider.notifier)
                            .updateUser(
                              userId: existing.id,
                              fullName: nameController.text,
                              title: titleController.text,
                              departmentId: selectedDept.id,
                              departmentName: selectedDept.name,
                              role: selectedRole,
                              positionId: selectedPosId,
                              positionName: posName,
                              visibilityScopeOverride: scopeOverride,
                              visibleDepartmentIdsOverride: overrideIds,
                              effectiveScope:
                                  currentPos?.defaultVisibilityScope ??
                                      VisibilityScope.sameDepartment,
                            );
                        didUpdate = true;
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      }
                    } on HospitalApiException catch (err) {
                      setState(() => errorText = err.message);
                    }
                  },
                  child: Text(
                    existing == null ? 'Tạo & cấp mã kích hoạt' : 'Lưu thay đổi',
                  ),
                ),
              ],
            );
          },
        ),
      );
      empController.dispose();
      nameController.dispose();
      titleController.dispose();
      quotaMbController.dispose();

      if (result != null) {
        await showActivationCodeDialog(result);
      } else if (existing != null && didUpdate) {
        notify('Đã cập nhật thông tin nhân viên.');
      }
    }

    Future<void> showPositionDialog({HospitalPosition? existing}) async {
      final codeCtrl = TextEditingController(text: existing?.code ?? '');
      final nameCtrl = TextEditingController(text: existing?.name ?? '');
      final descCtrl = TextEditingController(text: existing?.description ?? '');
      final levelCtrl =
          TextEditingController(text: '${existing?.level ?? 50}');
      final selectedPerms = <AppPermission>{...?existing?.permissions};
      var defaultScope =
          existing?.defaultVisibilityScope ?? VisibilityScope.sameDepartment;
      final selectedDeptIds = <String>{
        ...?existing?.defaultVisibleDepartmentIds,
      };
      String? errorText;

      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setState) => AlertDialog(
            title: Text(
              existing == null
                  ? 'Thêm chức vụ & phân quyền'
                  : 'Cập nhật chức vụ (${existing.code})',
            ),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: codeCtrl,
                            enabled: !(existing?.isSystem ?? false),
                            decoration: const InputDecoration(
                              labelText: 'Mã chức vụ',
                              hintText: 'VD: SHIFT_LEAD',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: levelCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Cấp bậc (số nhỏ = cao)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên chức vụ',
                        hintText: 'VD: Tổ trưởng trực đêm',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      decoration: const InputDecoration(labelText: 'Mô tả'),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Quyền hạn chức năng',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: p.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        children: [
                          for (final perm in AppPermission.values)
                            CheckboxListTile(
                              dense: true,
                              value: selectedPerms.contains(perm),
                              title: Text(
                                perm.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.inkPrimary,
                                ),
                              ),
                              onChanged: (checked) {
                                setState(() {
                                  if (checked == true) {
                                    selectedPerms.add(perm);
                                  } else {
                                    selectedPerms.remove(perm);
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<VisibilityScope>(
                      initialValue: defaultScope,
                      decoration: const InputDecoration(
                        labelText: 'Phạm vi hiển thị người dùng mặc định',
                      ),
                      items: [
                        for (final scope in VisibilityScope.values)
                          DropdownMenuItem(
                            value: scope,
                            child: Text(scope.label),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => defaultScope = v);
                      },
                    ),
                    if (defaultScope ==
                        VisibilityScope.selectedDepartments) ...[
                      const SizedBox(height: 8),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 150),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.border),
                        ),
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            for (final d in departments)
                              CheckboxListTile(
                                dense: true,
                                value: selectedDeptIds.contains(d.id),
                                title: Text(
                                  '${d.name} (${d.unitType.label})',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.inkPrimary,
                                  ),
                                ),
                                onChanged: (checked) {
                                  setState(() {
                                    if (checked == true) {
                                      selectedDeptIds.add(d.id);
                                    } else {
                                      selectedDeptIds.remove(d.id);
                                    }
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorText!,
                        style: TextStyle(
                          color: p.crimsonInk,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () async {
                  if (codeCtrl.text.trim().isEmpty ||
                      nameCtrl.text.trim().isEmpty) {
                    setState(
                      () => errorText = 'Mã và tên chức vụ không được để trống.',
                    );
                    return;
                  }
                  final level = int.tryParse(levelCtrl.text.trim()) ?? 100;
                  final visIds =
                      defaultScope == VisibilityScope.selectedDepartments
                          ? selectedDeptIds.toList()
                          : const <String>[];
                  try {
                    if (existing == null) {
                      await ref
                          .read(adminPositionsProvider.notifier)
                          .createPosition(
                            code: codeCtrl.text,
                            name: nameCtrl.text,
                            description: descCtrl.text,
                            level: level,
                            permissions: selectedPerms.toList(),
                            defaultVisibilityScope: defaultScope,
                            defaultVisibleDepartmentIds: visIds,
                          );
                    } else {
                      await ref
                          .read(adminPositionsProvider.notifier)
                          .updatePosition(
                            positionId: existing.id,
                            code: codeCtrl.text,
                            name: nameCtrl.text,
                            description: descCtrl.text,
                            level: level,
                            permissions: selectedPerms.toList(),
                            defaultVisibilityScope: defaultScope,
                            defaultVisibleDepartmentIds: visIds,
                          );
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    notify(
                      existing == null
                          ? 'Đã thêm chức vụ mới.'
                          : 'Đã cập nhật chức vụ & quyền.',
                    );
                  } on HospitalApiException catch (err) {
                    setState(() => errorText = err.message);
                  }
                },
                child: Text(existing == null ? 'Thêm chức vụ' : 'Lưu thay đổi'),
              ),
            ],
          ),
        ),
      );
      codeCtrl.dispose();
      nameCtrl.dispose();
      descCtrl.dispose();
      levelCtrl.dispose();
    }

    Widget buildHeaderAction() => switch (activeTab) {
      _AdminTab.users => FilledButton.icon(
        onPressed: () => showUserDialog(),
        icon: const Icon(Icons.person_add_outlined, size: 16),
        label: const Text('Cấp tài khoản mới'),
      ),
      _AdminTab.departments => FilledButton.icon(
        onPressed: () => showDepartmentEditorDialog(
          context,
          ref,
          departments: departments,
          onNotify: notify,
        ),
        icon: const Icon(Icons.add_business_outlined, size: 16),
        label: const Text('Thêm đơn vị mới'),
      ),
      _AdminTab.positions => FilledButton.icon(
        onPressed: () => showPositionDialog(),
        icon: const Icon(Icons.add_moderator_outlined, size: 16),
        label: const Text('Thêm chức vụ'),
      ),
      _AdminTab.auditLogs => OutlinedButton.icon(
        onPressed: () => ref.read(auditLogsProvider.notifier).refreshFromServer(),
        icon: const Icon(Icons.refresh_outlined, size: 16),
        label: const Text('Làm mới'),
      ),
    };

    Widget buildUsersTab() {
      return ListView.separated(
        padding: const EdgeInsets.all(24),
        itemCount: users.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, index) {
          final u = users[index];
          final statusText = switch (u.status) {
            AccountStatus.active => 'Hoạt động',
            AccountStatus.pendingActivation => 'Chờ kích hoạt',
            AccountStatus.suspended => 'Tạm khóa',
            AccountStatus.deactivated => 'Ngừng sử dụng',
          };
          final statusDot = switch (u.status) {
            AccountStatus.active => p.leafGreenDot,
            AccountStatus.pendingActivation => p.amberDot,
            AccountStatus.suspended => p.crimsonDot,
            AccountStatus.deactivated => p.inkMuted,
          };
          final scopeBadge = u.visibilityScopeOverride != null
              ? 'Ghi đè: ${u.effectiveVisibilityScope.label}'
              : 'Xem: ${u.effectiveVisibilityScope.label}';
          return Card(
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
                    userId: u.id,
                    fullName: u.fullName,
                    avatarVersion: u.avatarVersion,
                    size: 40,
                    presence: u.presence,
                    dotBorderColor: p.surface,
                    borderRadius: 8,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${u.fullName} (${u.employeeCode})',
                          style: AppTheme.tabular(
                            TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: p.inkPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${u.departmentName} • ${u.positionName.isNotEmpty ? u.positionName : u.title} • Thiết bị: ${u.activeDevices}',
                          style: AppTheme.tabular(
                            TextStyle(
                              fontSize: 12,
                              color: p.inkSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            HospitalMetaTag(
                              label: statusText,
                              dotColor: statusDot,
                            ),
                            HospitalMetaTag(
                              label: scopeBadge,
                            ),
                            HospitalMetaTag(
                              label:
                                  'Tài liệu: ${MessageMediaCodec.formatBytes(u.storageUsedBytes)} / ${MessageMediaCodec.formatBytes(u.storageQuotaBytes)}',
                              dotColor: u.storageQuotaBytes > 0 &&
                                      u.storageUsedBytes > u.storageQuotaBytes
                                  ? AppTheme.crimsonUrgent
                                  : (u.storageQuotaBytes > 0 &&
                                          u.storageUsedBytes /
                                                  u.storageQuotaBytes >=
                                              0.8
                                      ? AppTheme.dutyAmber
                                      : p.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: 220,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: u.storageQuotaBytes > 0
                                  ? (u.storageUsedBytes / u.storageQuotaBytes)
                                      .clamp(0.0, 1.0)
                                  : (u.storageUsedBytes > 0 ? 1.0 : 0.0),
                              minHeight: 4,
                              backgroundColor: p.border,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                u.storageQuotaBytes > 0 &&
                                        u.storageUsedBytes > u.storageQuotaBytes
                                    ? AppTheme.crimsonUrgent
                                    : (u.storageQuotaBytes > 0 &&
                                            u.storageUsedBytes /
                                                    u.storageQuotaBytes >=
                                                0.8
                                        ? AppTheme.dutyAmber
                                        : p.primary),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final newBytes = await showAdminStorageQuotaDialog(
                            context: context,
                            user: u,
                          );
                          if (newBytes == null) return;
                          try {
                            await ref
                                .read(adminUsersProvider.notifier)
                                .updateUserStorageQuota(
                                  userId: u.id,
                                  storageQuotaBytes: newBytes,
                                );
                            notify(
                              'Đã cập nhật dung lượng cho ${u.employeeCode}: ${MessageMediaCodec.formatBytes(newBytes)}.',
                            );
                          } on HospitalApiException catch (err) {
                            notify(err.message, isError: true);
                          }
                        },
                        icon: const Icon(Icons.storage_outlined, size: 15),
                        label: const Text('Dung lượng'),
                      ),
                      OutlinedButton(
                        onPressed: () => showUserDialog(existing: u),
                        child: const Text('Sửa'),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          try {
                            final res = await ref
                                .read(adminUsersProvider.notifier)
                                .resetActivationCode(u.id);
                            await showActivationCodeDialog(res);
                          } on HospitalApiException catch (err) {
                            notify(err.message, isError: true);
                          }
                        },
                        child: const Text('Cấp lại mã'),
                      ),
                      OutlinedButton(
                        onPressed: () => ref
                            .read(adminUsersProvider.notifier)
                            .revokeSessions(u.id),
                        child: const Text('Thu hồi thiết bị'),
                      ),
                      TextButton(
                        onPressed: () async {
                          try {
                            await ref
                                .read(adminUsersProvider.notifier)
                                .toggleSuspend(u.id);
                          } on HospitalApiException catch (err) {
                            notify(err.message, isError: true);
                          }
                        },
                        child: Text(
                          u.status == AccountStatus.suspended
                              ? 'Mở khóa'
                              : 'Khóa',
                          style: TextStyle(color: p.crimsonInk),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    Widget buildDepartmentsTab() {
      final tree = _buildDeptTree(departments).where((node) {
        if (deptUnitFilter.value == null) return true;
        return node.department.unitType == deptUnitFilter.value;
      }).toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  HospitalFilterChip(
                    label: 'Tất cả',
                    selected: deptUnitFilter.value == null,
                    onTap: () => deptUnitFilter.value = null,
                  ),
                  const SizedBox(width: 8),
                  for (final t in DepartmentUnitType.values) ...[
                    HospitalFilterChip(
                      label: t.label,
                      selected: deptUnitFilter.value == t,
                      onTap: () => deptUnitFilter.value = t,
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(24),
              itemCount: tree.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, index) {
                final node = tree[index];
                final d = node.department;
                return Padding(
                  padding: EdgeInsets.only(left: node.depth * 24.0),
                  child: Card(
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
                          switch (d.unitType) {
                            DepartmentUnitType.board =>
                              Icons.account_balance_outlined,
                            DepartmentUnitType.khoa =>
                              Icons.local_hospital_outlined,
                            DepartmentUnitType.phong =>
                              Icons.corporate_fare_outlined,
                            DepartmentUnitType.trungTam => Icons.hub_outlined,
                            DepartmentUnitType.toTruc => Icons.groups_outlined,
                          },
                          size: 18,
                          color: p.primary,
                        ),
                      ),
                      title: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${d.name} (${d.code})',
                            style: AppTheme.tabular(
                              TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: p.inkPrimary,
                              ),
                            ),
                          ),
                          HospitalMetaTag(label: d.unitType.label),
                          if (!d.isActive)
                            HospitalMetaTag(
                              label: 'Ngừng hoạt động',
                              dotColor: p.crimsonDot,
                            ),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${d.description.isNotEmpty ? "${d.description} • " : ""}Nhân sự: ${d.staffCount}',
                          style: AppTheme.tabular(
                            TextStyle(
                              fontSize: 12,
                              color: p.inkSecondary,
                            ),
                          ),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton(
                            onPressed: () => showDepartmentEditorDialog(
                              context,
                              ref,
                              existing: d,
                              departments: departments,
                              onNotify: notify,
                            ),
                            child: const Text('Sửa'),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => confirmAndDeleteDepartment(
                              context,
                              ref,
                              department: d,
                              onNotify: notify,
                            ),
                            child: Text(
                              'Xóa',
                              style: TextStyle(color: p.crimsonInk),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

    Widget buildPositionsTab() {
      return ListView.separated(
        padding: const EdgeInsets.all(24),
        itemCount: positions.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, index) {
          final pos = positions[index];
          return Card(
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.badge_outlined,
                      size: 18,
                      color: p.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${pos.name} (${pos.code})',
                              style: AppTheme.tabular(
                                TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: p.inkPrimary,
                                ),
                              ),
                            ),
                            if (pos.isSystem)
                              const HospitalMetaTag(label: 'Hệ thống'),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${pos.description.isNotEmpty ? "${pos.description} • " : ""}Cấp bậc: ${pos.level} • Nhân sự: ${pos.userCount} • Phạm vi xem: ${pos.defaultVisibilityScope.label}',
                          style: AppTheme.tabular(
                            TextStyle(
                              fontSize: 12,
                              color: p.inkSecondary,
                            ),
                          ),
                        ),
                        if (pos.permissions.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final perm in pos.permissions)
                                HospitalMetaTag(label: perm.shortLabel),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton(
                        onPressed: () => showPositionDialog(existing: pos),
                        child: const Text('Sửa'),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: (pos.isSystem || pos.userCount > 0)
                            ? null
                            : () async {
                                try {
                                  await ref
                                      .read(adminPositionsProvider.notifier)
                                      .deletePosition(pos.id);
                                  notify('Đã xóa chức vụ.');
                                } on HospitalApiException catch (err) {
                                  notify(err.message, isError: true);
                                }
                              },
                        child: Text(
                          'Xóa',
                          style: TextStyle(
                            color: (pos.isSystem || pos.userCount > 0)
                                ? p.inkMuted
                                : p.crimsonInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    Widget buildAuditTab() => AuditLogTab(onNotify: notify);

    return ColoredBox(
      color: p.canvas,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: p.surface,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quản trị & Cấp phát tài khoản (IT Admin)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: p.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Cấp phát tập trung • Khoa/Phòng/Trung tâm • Phân quyền chức vụ • Audit Log',
                      style: TextStyle(
                        fontSize: 13,
                        color: p.inkSecondary,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (effectiveTabs.length > 1)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedButton<_AdminTab>(
                          style: SegmentedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            visualDensity: VisualDensity.compact,
                          ),
                          segments: [
                            for (final t in effectiveTabs)
                              ButtonSegment(
                                value: t,
                                label: Text(switch (t) {
                                  _AdminTab.users => 'Nhân viên',
                                  _AdminTab.departments => 'Khoa / Phòng / TT',
                                  _AdminTab.positions => 'Chức vụ & Quyền',
                                  _AdminTab.auditLogs => 'Audit Log',
                                }),
                              ),
                          ],
                          selected: {activeTab},
                          onSelectionChanged: (s) => selectedTab.value = s.first,
                        ),
                      ),
                    buildHeaderAction(),
                  ],
                ),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
            child: Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Tổng tài khoản đã cấp',
                    value: '${users.length}',
                    tone: p.inkPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Khoa / Phòng / Trung tâm',
                    value: '${departments.length}',
                    tone: p.inkPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Chức vụ đang cấu hình',
                    value: '${positions.length}',
                    tone: p.inkPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Thiết bị đang mở / Chờ KH',
                    value: '$totalDevices / $pendingCount',
                    tone: pendingCount > 0 ? p.amberInk : p.inkPrimary,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (activeTab) {
              _AdminTab.users => buildUsersTab(),
              _AdminTab.departments => buildDepartmentsTab(),
              _AdminTab.positions => buildPositionsTab(),
              _AdminTab.auditLogs => buildAuditTab(),
            },
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.tone,
  });

  final String label;
  final String value;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: p.inkSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: AppTheme.tabular(
              TextStyle(
                fontSize: 28,
                height: 1.1,
                fontWeight: FontWeight.w500,
                color: tone,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
