import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/models/document_models.dart';
import '../../../domain/models/message_media_codec.dart';
import '../providers/documents_providers.dart';
import 'folder_tree_widgets.dart';

Future<String?> showFolderNameDialog({
  required BuildContext context,
  required String title,
  String initialName = '',
  String confirmLabel = 'Lưu',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _SingleNameInputDialog(
      title: title,
      labelText: 'Tên thư mục',
      hintText: 'VD: Hồ sơ hội chẩn tháng 12',
      emptyErrorText: 'Vui lòng nhập tên thư mục.',
      initialValue: initialName,
      confirmLabel: confirmLabel,
      width: 380,
    ),
  );
}

Future<String?> showDocumentRenameDialog({
  required BuildContext context,
  required String currentName,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _SingleNameInputDialog(
      title: 'Đổi tên tệp',
      labelText: 'Tên tệp',
      hintText: '',
      emptyErrorText: 'Tên tệp không được để trống.',
      initialValue: currentName,
      confirmLabel: 'Lưu tên mới',
      width: 400,
    ),
  );
}

class _SingleNameInputDialog extends HookWidget {
  const _SingleNameInputDialog({
    required this.title,
    required this.labelText,
    required this.hintText,
    required this.emptyErrorText,
    required this.initialValue,
    required this.confirmLabel,
    required this.width,
  });

  final String title;
  final String labelText;
  final String hintText;
  final String emptyErrorText;
  final String initialValue;
  final String confirmLabel;
  final double width;

  @override
  Widget build(BuildContext context) {
    final controller = useTextEditingController(text: initialValue);
    final errorText = useState<String?>(null);

    void submit() {
      final trimmed = controller.text.trim();
      if (trimmed.isEmpty) {
        errorText.value = emptyErrorText;
        return;
      }
      Navigator.of(context).pop(trimmed);
    }

    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: width,
        child: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: labelText,
            hintText: hintText.isEmpty ? null : hintText,
            errorText: errorText.value,
          ),
          onChanged: (_) {
            if (errorText.value != null) errorText.value = null;
          },
          onSubmitted: (_) => submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: submit,
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

/// Sentinel returned by [showFolderPickerDialog] when the user cancels.
final class FolderPickerSelection {
  const FolderPickerSelection(this.folderId);

  /// `null` means the root ("Tất cả tài liệu") folder.
  final String? folderId;
}

Future<FolderPickerSelection?> showFolderPickerDialog({
  required BuildContext context,
  required String title,
  String confirmLabel = 'Chọn thư mục này',
  String? initialFolderId,
  Set<String> excludedFolderIds = const <String>{},
  bool showQuotaBanner = false,
}) {
  return showDialog<FolderPickerSelection>(
    context: context,
    builder: (_) => _FolderPickerDialog(
      title: title,
      confirmLabel: confirmLabel,
      initialFolderId: initialFolderId,
      excludedFolderIds: excludedFolderIds,
      showQuotaBanner: showQuotaBanner,
    ),
  );
}

class _FolderPickerDialog extends HookConsumerWidget {
  const _FolderPickerDialog({
    required this.title,
    required this.confirmLabel,
    required this.initialFolderId,
    required this.excludedFolderIds,
    required this.showQuotaBanner,
  });

  final String title;
  final String confirmLabel;
  final String? initialFolderId;
  final Set<String> excludedFolderIds;
  final bool showQuotaBanner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final state = ref.watch(documentsProvider);
    final selectedId = useState<String?>(initialFolderId);
    final expanded = useState<Set<String>>({...state.expandedFolderIds});

    useEffect(() {
      Future.microtask(() => ref.read(documentsProvider.notifier).refresh());
      return null;
    }, const []);

    List<Widget> buildNodes(String? parentId, int depth) {
      final children = state
          .subfoldersOf(parentId)
          .where((f) => !excludedFolderIds.contains(f.id))
          .toList();
      final out = <Widget>[];
      for (final f in children) {
        final childList = state
            .subfoldersOf(f.id)
            .where((c) => !excludedFolderIds.contains(c.id))
            .toList();
        final isExpanded = expanded.value.contains(f.id);
        final isSelected = selectedId.value == f.id;
        out.add(
          Material(
            color: isSelected ? p.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => selectedId.value = f.id,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  8.0 + depth * 16.0,
                  8,
                  12,
                  8,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      child: childList.isNotEmpty
                          ? InkWell(
                              onTap: () {
                                final next = Set<String>.from(expanded.value);
                                if (!next.remove(f.id)) next.add(f.id);
                                expanded.value = next;
                              },
                              child: Icon(
                                isExpanded
                                    ? Icons.keyboard_arrow_down_rounded
                                    : Icons.keyboard_arrow_right_rounded,
                                size: 16,
                                color: p.inkSecondary,
                              ),
                            )
                          : null,
                    ),
                    Icon(
                      isSelected
                          ? Icons.folder_open_rounded
                          : Icons.folder_outlined,
                      size: 18,
                      color: isSelected ? p.primary : p.inkSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        f.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected ? p.primary : p.inkPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        if (childList.isNotEmpty && isExpanded) {
          out.addAll(buildNodes(f.id, depth + 1));
        }
      }
      return out;
    }

    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showQuotaBanner) ...[
              StorageQuotaCard(quota: state.quota),
              const SizedBox(height: 12),
            ],
            Container(
              height: 280,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  Material(
                    color: selectedId.value == null
                        ? p.primarySoft
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => selectedId.value = null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.folder_copy_outlined,
                              size: 18,
                              color: selectedId.value == null
                                  ? p.primary
                                  : p.inkSecondary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Thư mục gốc (Tài liệu của tôi)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: selectedId.value == null
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: selectedId.value == null
                                    ? p.primary
                                    : p.inkPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...buildNodes(null, 1),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final name = await showFolderNameDialog(
                    context: context,
                    title: 'Tạo thư mục mới',
                    confirmLabel: 'Tạo',
                  );
                  if (name == null || !context.mounted) return;
                  final res = await ref
                      .read(documentsProvider.notifier)
                      .createFolder(parentId: selectedId.value, name: name);
                  if (!context.mounted) return;
                  if (res.error != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res.error!),
                        backgroundColor: AppTheme.crimsonUrgent,
                      ),
                    );
                    return;
                  }
                  if (selectedId.value != null) {
                    expanded.value = {...expanded.value, selectedId.value!};
                  }
                  selectedId.value = res.folder?.id;
                },
                icon: const Icon(Icons.create_new_folder_outlined, size: 16),
                label: const Text('Tạo thư mục mới tại đây'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop(FolderPickerSelection(selectedId.value)),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

Future<PersonalDocument?> showDocumentPickerDialog({
  required BuildContext context,
}) {
  return showDialog<PersonalDocument>(
    context: context,
    builder: (_) => const _DocumentPickerDialog(),
  );
}

class _DocumentPickerDialog extends HookConsumerWidget {
  const _DocumentPickerDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final state = ref.watch(documentsProvider);
    final selectedFolderId = useState<String?>(null);
    final searchCtrl = useTextEditingController();
    final query = useState('');
    final selectedDoc = useState<PersonalDocument?>(null);
    final expanded = useState<Set<String>>({...state.expandedFolderIds});

    useEffect(() {
      Future.microtask(() => ref.read(documentsProvider.notifier).refresh());
      return null;
    }, const []);

    final docs = query.value.trim().isNotEmpty
        ? state.documents
              .where(
                (d) => d.name.toLowerCase().contains(
                  query.value.trim().toLowerCase(),
                ),
              )
              .toList()
        : state.documentsInFolder(selectedFolderId.value);

    List<Widget> buildTree(String? parentId, int depth) {
      final children = state.subfoldersOf(parentId);
      final out = <Widget>[];
      for (final f in children) {
        final hasChildren = state.subfoldersOf(f.id).isNotEmpty;
        final isExpanded = expanded.value.contains(f.id);
        final isSelected = selectedFolderId.value == f.id;
        out.add(
          Material(
            color: isSelected ? p.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => selectedFolderId.value = f.id,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  8.0 + depth * 14.0,
                  8,
                  8,
                  8,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      child: hasChildren
                          ? InkWell(
                              onTap: () {
                                final next = Set<String>.from(expanded.value);
                                if (!next.remove(f.id)) next.add(f.id);
                                expanded.value = next;
                              },
                              child: Icon(
                                isExpanded
                                    ? Icons.keyboard_arrow_down_rounded
                                    : Icons.keyboard_arrow_right_rounded,
                                size: 16,
                                color: p.inkSecondary,
                              ),
                            )
                          : null,
                    ),
                    Icon(
                      isSelected
                          ? Icons.folder_open_rounded
                          : Icons.folder_outlined,
                      size: 16,
                      color: isSelected ? p.primary : p.inkSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        f.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected ? p.primary : p.inkPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        if (hasChildren && isExpanded) {
          out.addAll(buildTree(f.id, depth + 1));
        }
      }
      return out;
    }

    return AlertDialog(
      title: const Text('Gửi tệp từ Tài liệu của tôi'),
      content: SizedBox(
        width: 720,
        height: 440,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 220,
              child: Container(
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.border),
                ),
                child: ListView(
                  padding: const EdgeInsets.all(8),
                  children: [
                    Material(
                      color: selectedFolderId.value == null
                          ? p.primarySoft
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => selectedFolderId.value = null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.folder_copy_outlined,
                                size: 16,
                                color: selectedFolderId.value == null
                                    ? p.primary
                                    : p.inkSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Thư mục gốc',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selectedFolderId.value == null
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: selectedFolderId.value == null
                                      ? p.primary
                                      : p.inkPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...buildTree(null, 1),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: searchCtrl,
                    onChanged: (v) => query.value = v,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_outlined, size: 18),
                      hintText: 'Tìm tệp trong Tài liệu của tôi...',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.border),
                      ),
                      child: docs.isEmpty
                          ? Center(
                              child: Text(
                                'Chưa có tệp trong thư mục này.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.inkMuted,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(8),
                              itemCount: docs.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 4),
                              itemBuilder: (_, idx) {
                                final doc = docs[idx];
                                final isPicked =
                                    selectedDoc.value?.id == doc.id;
                                return Material(
                                  color: isPicked
                                      ? p.primarySoft
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  child: ListTile(
                                    dense: true,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    leading: Icon(
                                      doc.isImage
                                          ? Icons.image_outlined
                                          : Icons.insert_drive_file_outlined,
                                      size: 20,
                                      color: isPicked
                                          ? p.primary
                                          : p.inkSecondary,
                                    ),
                                    title: Text(
                                      doc.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: isPicked
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: p.inkPrimary,
                                      ),
                                    ),
                                    subtitle: Text(
                                      MessageMediaCodec.formatBytes(
                                        doc.sizeBytes,
                                      ),
                                      style: AppTheme.tabular(
                                        TextStyle(
                                          fontSize: 11,
                                          color: p.inkMuted,
                                        ),
                                      ),
                                    ),
                                    onTap: () => selectedDoc.value = doc,
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton.icon(
          onPressed: selectedDoc.value == null
              ? null
              : () => Navigator.of(context).pop(selectedDoc.value),
          icon: const Icon(Icons.send_outlined, size: 16),
          label: const Text('Gửi tệp'),
        ),
      ],
    );
  }
}
