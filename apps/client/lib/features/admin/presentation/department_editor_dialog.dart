import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/remote/hospital_api_client.dart';
import '../../../domain/models/department.dart';
import '../providers/admin_providers.dart';

Set<String> _collectDescendantIds(List<Department> all, String rootId) {
  final out = <String>{rootId};
  var changed = true;
  while (changed) {
    changed = false;
    for (final d in all) {
      if (d.parentId != null && out.contains(d.parentId) && out.add(d.id)) {
        changed = true;
      }
    }
  }
  return out;
}

/// Shared modal dialog for creating or editing a hospital unit
/// (`Ban Giám đốc`, `Khoa`, `Phòng`, `Trung tâm`, `Tổ trực`).
Future<bool> showDepartmentEditorDialog(
  BuildContext context,
  WidgetRef ref, {
  Department? existing,
  required List<Department> departments,
  required void Function(String message, {bool isError}) onNotify,
}) async {
  final codeCtrl = TextEditingController(text: existing?.code ?? '');
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final descCtrl = TextEditingController(text: existing?.description ?? '');
  final sortCtrl = TextEditingController(
    text: '${existing?.sortOrder ?? (departments.length + 1)}',
  );
  var unitType = existing?.unitType ?? DepartmentUnitType.khoa;
  var parentId = existing?.parentId;
  var isActive = existing?.isActive ?? true;
  var autoCreateRoom = true;
  var saved = false;
  String? errorText;

  final forbiddenParents = existing == null
      ? const <String>{}
      : _collectDescendantIds(departments, existing.id);
  final candidateParents = departments
      .where((d) => !forbiddenParents.contains(d.id))
      .toList();

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      return StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            existing == null
                ? 'Thêm Khoa / Phòng / Trung tâm'
                : 'Cập nhật đơn vị (${existing.code})',
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<DepartmentUnitType>(
                    initialValue: unitType,
                    decoration: const InputDecoration(
                      labelText: 'Loại đơn vị',
                    ),
                    items: [
                      for (final t in DepartmentUnitType.values)
                        DropdownMenuItem(value: t, child: Text(t.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => unitType = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: candidateParents.any((d) => d.id == parentId)
                        ? parentId
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Đơn vị cấp trên',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Không có (cấp cao nhất)'),
                      ),
                      for (final d in candidateParents)
                        DropdownMenuItem<String?>(
                          value: d.id,
                          child: Text('${d.name} (${d.unitType.label})'),
                        ),
                    ],
                    onChanged: (v) => setState(() => parentId = v),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: codeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Mã đơn vị',
                            hintText: 'VD: TTXN',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: sortCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Thứ tự',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tên Khoa / Phòng / Trung tâm',
                      hintText: 'VD: Trung tâm Xét nghiệm',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Mô tả chức năng',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (existing == null)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: autoCreateRoom,
                      title: const Text(
                        'Tự động tạo phòng chat chung cho đơn vị',
                        style: TextStyle(fontSize: 13),
                      ),
                      onChanged: (v) =>
                          setState(() => autoCreateRoom = v ?? true),
                    )
                  else
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: isActive,
                      title: const Text(
                        'Đơn vị đang hoạt động',
                        style: TextStyle(fontSize: 13),
                      ),
                      onChanged: (v) => setState(() => isActive = v),
                    ),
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
                    () => errorText = 'Mã và tên đơn vị không được để trống',
                  );
                  return;
                }
                final order = int.tryParse(sortCtrl.text.trim()) ?? 0;
                try {
                  if (existing == null) {
                    await ref
                        .read(adminDepartmentsProvider.notifier)
                        .createDepartment(
                          parentId: parentId,
                          code: codeCtrl.text,
                          name: nameCtrl.text,
                          unitType: unitType,
                          description: descCtrl.text,
                          sortOrder: order,
                          autoCreateRoom: autoCreateRoom,
                        );
                  } else {
                    await ref
                        .read(adminDepartmentsProvider.notifier)
                        .updateDepartment(
                          departmentId: existing.id,
                          parentId: parentId,
                          code: codeCtrl.text,
                          name: nameCtrl.text,
                          unitType: unitType,
                          description: descCtrl.text,
                          sortOrder: order,
                          isActive: isActive,
                        );
                  }
                  saved = true;
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  onNotify(
                    existing == null
                        ? 'Đã thêm đơn vị mới.'
                        : 'Đã cập nhật đơn vị.',
                  );
                } on HospitalApiException catch (err) {
                  setState(() => errorText = err.message);
                }
              },
              child: Text(existing == null ? 'Thêm đơn vị' : 'Lưu thay đổi'),
            ),
          ],
        ),
      );
    },
  );

  codeCtrl.dispose();
  nameCtrl.dispose();
  descCtrl.dispose();
  sortCtrl.dispose();
  return saved;
}

/// Shared confirmation dialog before deleting a department.
Future<bool> confirmAndDeleteDepartment(
  BuildContext context,
  WidgetRef ref, {
  required Department department,
  required void Function(String message, {bool isError}) onNotify,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Xác nhận xóa đơn vị'),
      content: Text(
        'Bạn có chắc muốn xóa "${department.name}" (${department.code})?\n'
        'Chỉ có thể xóa khi đơn vị không còn nhân sự và đơn vị cấp dưới.',
        style: TextStyle(fontSize: 13, color: ctx.palette.inkSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.crimsonUrgent,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Xóa đơn vị'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  try {
    await ref
        .read(adminDepartmentsProvider.notifier)
        .deleteDepartment(department.id);
    onNotify('Đã xóa đơn vị.');
    return true;
  } on HospitalApiException catch (err) {
    onNotify(err.message, isError: true);
    return false;
  }
}
