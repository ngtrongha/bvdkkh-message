import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/models/document_models.dart';
import '../../../domain/models/message_media_codec.dart';
import '../../chat/presentation/chat_media_widgets.dart';
import '../providers/documents_providers.dart';
import 'document_dialogs.dart';
import 'folder_tree_widgets.dart';

IconData _iconForDocument(PersonalDocument doc) {
  if (doc.isImage) return Icons.image_outlined;
  return switch (doc.extension) {
    'pdf' => Icons.picture_as_pdf_outlined,
    'doc' || 'docx' || 'txt' => Icons.description_outlined,
    'xls' || 'xlsx' || 'csv' => Icons.table_chart_outlined,
    'ppt' || 'pptx' => Icons.slideshow_outlined,
    'zip' || 'rar' || '7z' => Icons.folder_zip_outlined,
    'mp4' => Icons.videocam_outlined,
    'mp3' || 'm4a' || 'wav' || 'ogg' || 'aac' => Icons.audio_file_outlined,
    'dcm' => Icons.medical_information_outlined,
    _ => Icons.insert_drive_file_outlined,
  };
}

String _formatDate(DateTime dt) {
  final local = dt.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
}

class MyDocumentsScreen extends HookConsumerWidget {
  const MyDocumentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final state = ref.watch(documentsProvider);
    final notifier = ref.read(documentsProvider.notifier);
    final searchCtrl = useTextEditingController(text: state.searchQuery);

    void notify(String msg, {bool isError = false}) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: isError ? AppTheme.crimsonUrgent : null,
            behavior: SnackBarBehavior.floating,
          ),
        );
    }

    Future<void> handleCreateFolder(String? parentId) async {
      final name = await showFolderNameDialog(
        context: context,
        title: parentId == null ? 'Tạo thư mục gốc mới' : 'Tạo thư mục con',
        confirmLabel: 'Tạo thư mục',
      );
      if (name == null) return;
      final res = await notifier.createFolder(parentId: parentId, name: name);
      if (res.error != null) {
        notify(res.error!, isError: true);
      } else {
        notify('Đã tạo thư mục "${res.folder!.name}".');
      }
    }

    Future<void> handleFolderAction(
      PersonalFolder folder,
      FolderTreeAction action,
    ) async {
      switch (action) {
        case FolderTreeAction.createChild:
          await handleCreateFolder(folder.id);
        case FolderTreeAction.rename:
          final name = await showFolderNameDialog(
            context: context,
            title: 'Đổi tên thư mục',
            initialName: folder.name,
            confirmLabel: 'Lưu tên mới',
          );
          if (name == null || name == folder.name) return;
          final err = await notifier.updateFolder(
            folderId: folder.id,
            name: name,
            parentId: folder.parentId,
          );
          if (err != null) {
            notify(err, isError: true);
          } else {
            notify('Đã đổi tên thư mục thành "$name".');
          }
        case FolderTreeAction.move:
          final excluded = state.descendantIdsOf(folder.id);
          final picked = await showFolderPickerDialog(
            context: context,
            title: 'Di chuyển "${folder.name}"',
            confirmLabel: 'Di chuyển tới đây',
            initialFolderId: folder.parentId,
            excludedFolderIds: excluded,
          );
          if (picked == null || picked.folderId == folder.parentId) return;
          final err = await notifier.updateFolder(
            folderId: folder.id,
            name: folder.name,
            parentId: picked.folderId,
          );
          if (err != null) {
            notify(err, isError: true);
          } else {
            notify('Đã di chuyển thư mục "${folder.name}".');
          }
        case FolderTreeAction.delete:
          final fileCount = state.totalFileCountInSubtree(folder.id);
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Xóa thư mục?'),
              content: Text(
                fileCount > 0
                    ? 'Thư mục "${folder.name}" cùng toàn bộ thư mục con và $fileCount tệp bên trong sẽ bị xóa vĩnh viễn.'
                    : 'Thư mục "${folder.name}" và các thư mục con bên trong sẽ bị xóa vĩnh viễn.',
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
                  child: const Text('Xóa'),
                ),
              ],
            ),
          );
          if (confirmed != true) return;
          final err = await notifier.deleteFolder(folder.id);
          if (err != null) {
            notify(err, isError: true);
          } else {
            notify('Đã xóa thư mục "${folder.name}".');
          }
      }
    }

    Future<void> handleUploadFiles() async {
      final picked = await openFiles();
      if (picked.isEmpty) return;
      final items = <({String name, dynamic bytes})>[];
      for (final f in picked) {
        final b = await f.readAsBytes();
        items.add((name: f.name, bytes: b));
      }
      final res = await notifier.uploadFiles(
        [for (final it in items) (name: it.name, bytes: it.bytes)],
        folderId: state.selectedFolderId,
      );
      if (res.error != null) {
        notify(
          res.uploaded > 0
              ? 'Đã tải ${res.uploaded} tệp. Lỗi: ${res.error}'
              : res.error!,
          isError: true,
        );
      } else if (res.uploaded > 0) {
        notify('Đã tải lên ${res.uploaded} tệp vào Tài liệu của tôi.');
      }
    }

    Future<void> handlePreviewOrDownload(PersonalDocument doc) async {
      if (doc.isImage) {
        try {
          final bytes = await notifier.downloadDocumentBytes(doc.id);
          if (bytes == null || !context.mounted) {
            notify('Chưa có dữ liệu ảnh xem trước.', isError: true);
            return;
          }
          await showChatImagePreviewDialog(
            context: context,
            ref: ref,
            bytes: bytes,
            fileName: doc.name,
          );
        } catch (err) {
          notify('Không thể xem trước ảnh: $err', isError: true);
        }
        return;
      }
      try {
        final saved = await notifier.saveDocumentToDisk(doc);
        if (saved != null) {
          notify('Đã lưu tệp: $saved');
        }
      } catch (err) {
        notify('Không thể tải tệp về máy: $err', isError: true);
      }
    }

    Future<void> handleRenameDocument(PersonalDocument doc) async {
      final name = await showDocumentRenameDialog(
        context: context,
        currentName: doc.name,
      );
      if (name == null || name == doc.name) return;
      final err = await notifier.updateDocument(
        documentId: doc.id,
        name: name,
        folderId: doc.folderId,
      );
      if (err != null) {
        notify(err, isError: true);
      } else {
        notify('Đã đổi tên tệp thành "$name".');
      }
    }

    Future<void> handleMoveDocument(PersonalDocument doc) async {
      final picked = await showFolderPickerDialog(
        context: context,
        title: 'Di chuyển "${doc.name}"',
        confirmLabel: 'Chuyển tới đây',
        initialFolderId: doc.folderId,
      );
      if (picked == null || picked.folderId == doc.folderId) return;
      final err = await notifier.updateDocument(
        documentId: doc.id,
        name: doc.name,
        folderId: picked.folderId,
      );
      if (err != null) {
        notify(err, isError: true);
      } else {
        notify('Đã di chuyển tệp "${doc.name}".');
      }
    }

    Future<void> handleDeleteDocument(PersonalDocument doc) async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Xóa tệp khỏi Tài liệu của tôi?'),
          content: Text(
            'Tệp "${doc.name}" (${MessageMediaCodec.formatBytes(doc.sizeBytes)}) sẽ bị xóa khỏi kho lưu trữ cá nhân. Tệp đã gửi trong lịch sử trò chuyện vẫn được giữ nguyên.',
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
              child: const Text('Xóa tệp'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      final err = await notifier.deleteDocument(doc.id);
      if (err != null) {
        notify(err, isError: true);
      } else {
        notify('Đã xóa tệp "${doc.name}".');
      }
    }

    final breadcrumbs = state.breadcrumbFor(state.selectedFolderId);
    final isSearching = state.searchQuery.trim().isNotEmpty;
    final subfolders = isSearching
        ? const <PersonalFolder>[]
        : state.subfoldersOf(state.selectedFolderId);
    final docs = state.visibleDocuments();

    return ColoredBox(
      color: p.canvas,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 280,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: p.border)),
              ),
              child: FolderTreePanel(
                state: state,
                onSelectFolder: (id) {
                  searchCtrl.clear();
                  notifier.setSearchQuery('');
                  notifier.selectFolder(id);
                },
                onToggleExpand: notifier.toggleExpand,
                onCreateRootFolder: () => handleCreateFolder(null),
                onFolderAction: handleFolderAction,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Toolbar
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: p.surface,
                    border: Border(bottom: BorderSide(color: p.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: () => notifier.selectFolder(null),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    'Tài liệu của tôi',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: breadcrumbs.isEmpty
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: breadcrumbs.isEmpty
                                          ? p.inkPrimary
                                          : p.primary,
                                    ),
                                  ),
                                ),
                              ),
                              for (var i = 0; i < breadcrumbs.length; i++) ...[
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: p.inkMuted,
                                ),
                                InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () =>
                                      notifier.selectFolder(breadcrumbs[i].id),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    child: Text(
                                      breadcrumbs[i].name,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: i == breadcrumbs.length - 1
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: i == breadcrumbs.length - 1
                                            ? p.inkPrimary
                                            : p.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 220,
                        height: 36,
                        child: TextField(
                          controller: searchCtrl,
                          onChanged: notifier.setSearchQuery,
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Tìm tài liệu...',
                            prefixIcon: const Icon(
                              Icons.search_outlined,
                              size: 16,
                            ),
                            suffixIcon: state.searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.close_outlined,
                                      size: 14,
                                    ),
                                    onPressed: () {
                                      searchCtrl.clear();
                                      notifier.setSearchQuery('');
                                    },
                                  )
                                : null,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () =>
                            handleCreateFolder(state.selectedFolderId),
                        icon: const Icon(
                          Icons.create_new_folder_outlined,
                          size: 16,
                        ),
                        label: const Text('Thư mục mới'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: state.isUploading ? null : handleUploadFiles,
                        icon: const Icon(Icons.upload_file_outlined, size: 16),
                        label: const Text('Tải tệp lên'),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Làm mới',
                        onPressed: state.isLoading ? null : notifier.refresh,
                        icon: Icon(
                          Icons.refresh_outlined,
                          size: 18,
                          color: p.inkSecondary,
                        ),
                      ),
                      IconButton(
                        tooltip: state.viewMode == DocumentViewMode.list
                            ? 'Xem dạng lưới'
                            : 'Xem dạng danh sách',
                        onPressed: () => notifier.setViewMode(
                          state.viewMode == DocumentViewMode.list
                              ? DocumentViewMode.grid
                              : DocumentViewMode.list,
                        ),
                        icon: Icon(
                          state.viewMode == DocumentViewMode.list
                              ? Icons.grid_view_outlined
                              : Icons.view_list_outlined,
                          size: 18,
                          color: p.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (state.isUploading && state.uploadProgressText != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    color: p.primarySoft,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          state.uploadProgressText!,
                          style: TextStyle(fontSize: 12, color: p.primary),
                        ),
                      ],
                    ),
                  ),
                if (state.errorMessage != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    color: p.crimsonSoft,
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 16,
                          color: p.crimsonInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            state.errorMessage!,
                            style: TextStyle(
                              fontSize: 12,
                              color: p.crimsonInk,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.close,
                            size: 16,
                            color: p.crimsonInk,
                          ),
                          onPressed: notifier.clearError,
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: state.isLoading &&
                          state.folders.isEmpty &&
                          state.documents.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : (subfolders.isEmpty && docs.isEmpty)
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSearching
                                    ? Icons.search_off_outlined
                                    : Icons.folder_open_outlined,
                                size: 40,
                                color: p.inkMuted,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                isSearching
                                    ? 'Không tìm thấy tài liệu phù hợp.'
                                    : 'Thư mục này chưa có nội dung.',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: p.inkSecondary,
                                ),
                              ),
                              if (!isSearching) ...[
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: handleUploadFiles,
                                  icon: const Icon(
                                    Icons.upload_file_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Tải tệp đầu tiên lên'),
                                ),
                              ],
                            ],
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            if (subfolders.isNotEmpty) ...[
                              Text(
                                'Thư mục (${subfolders.length})',
                                style: AppTheme.tabular(
                                  TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: p.inkSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  for (final f in subfolders)
                                    _FolderCard(
                                      folder: f,
                                      fileCount: state.totalFileCountInSubtree(
                                        f.id,
                                      ),
                                      onOpen: () {
                                        if (state.selectedFolderId != null) {
                                          notifier.expandFolder(
                                            state.selectedFolderId!,
                                          );
                                        }
                                        notifier.selectFolder(f.id);
                                      },
                                      onAction: (a) =>
                                          handleFolderAction(f, a),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 20),
                            ],
                            if (docs.isNotEmpty) ...[
                              Text(
                                isSearching
                                    ? 'Kết quả tìm kiếm (${docs.length})'
                                    : 'Tệp (${docs.length})',
                                style: AppTheme.tabular(
                                  TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: p.inkSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (state.viewMode == DocumentViewMode.list)
                                Column(
                                  children: [
                                    for (final doc in docs) ...[
                                      _DocumentListRow(
                                        doc: doc,
                                        onPrimaryAction: () =>
                                            handlePreviewOrDownload(doc),
                                        onDownload: () async {
                                          final saved = await notifier
                                              .saveDocumentToDisk(doc);
                                          if (saved != null) {
                                            notify('Đã lưu tệp: $saved');
                                          }
                                        },
                                        onRename: () =>
                                            handleRenameDocument(doc),
                                        onMove: () => handleMoveDocument(doc),
                                        onDelete: () =>
                                            handleDeleteDocument(doc),
                                      ),
                                      const SizedBox(height: 8),
                                    ],
                                  ],
                                )
                              else
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    for (final doc in docs)
                                      _DocumentGridCard(
                                        doc: doc,
                                        onPrimaryAction: () =>
                                            handlePreviewOrDownload(doc),
                                        onDownload: () async {
                                          final saved = await notifier
                                              .saveDocumentToDisk(doc);
                                          if (saved != null) {
                                            notify('Đã lưu tệp: $saved');
                                          }
                                        },
                                        onRename: () =>
                                            handleRenameDocument(doc),
                                        onMove: () => handleMoveDocument(doc),
                                        onDelete: () =>
                                            handleDeleteDocument(doc),
                                      ),
                                  ],
                                ),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FolderCard extends StatelessWidget {
  const _FolderCard({
    required this.folder,
    required this.fileCount,
    required this.onOpen,
    required this.onAction,
  });

  final PersonalFolder folder;
  final int fileCount;
  final VoidCallback onOpen;
  final ValueChanged<FolderTreeAction> onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: 220,
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onOpen,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: p.primarySoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.folder_outlined,
                    size: 18,
                    color: p.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: p.inkPrimary,
                        ),
                      ),
                      Text(
                        '$fileCount tệp',
                        style: AppTheme.tabular(
                          TextStyle(fontSize: 11, color: p.inkMuted),
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<FolderTreeAction>(
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 16,
                    color: p.inkMuted,
                  ),
                  onSelected: onAction,
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: FolderTreeAction.createChild,
                      child: Text('Tạo thư mục con'),
                    ),
                    const PopupMenuItem(
                      value: FolderTreeAction.rename,
                      child: Text('Đổi tên'),
                    ),
                    const PopupMenuItem(
                      value: FolderTreeAction.move,
                      child: Text('Di chuyển...'),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: FolderTreeAction.delete,
                      child: Text(
                        'Xóa thư mục',
                        style: TextStyle(color: p.crimsonInk),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DocumentListRow extends StatelessWidget {
  const _DocumentListRow({
    required this.doc,
    required this.onPrimaryAction,
    required this.onDownload,
    required this.onRename,
    required this.onMove,
    required this.onDelete,
  });

  final PersonalDocument doc;
  final VoidCallback onPrimaryAction;
  final VoidCallback onDownload;
  final VoidCallback onRename;
  final VoidCallback onMove;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPrimaryAction,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  _iconForDocument(doc),
                  size: 20,
                  color: p.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: p.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${MessageMediaCodec.formatBytes(doc.sizeBytes)} • ${_formatDate(doc.updatedAt)}',
                      style: AppTheme.tabular(
                        TextStyle(fontSize: 11, color: p.inkMuted),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: doc.isImage ? 'Xem trước ảnh' : 'Tải về máy',
                onPressed: onPrimaryAction,
                icon: Icon(
                  doc.isImage
                      ? Icons.visibility_outlined
                      : Icons.download_outlined,
                  size: 18,
                  color: p.inkSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Đổi tên',
                onPressed: onRename,
                icon: Icon(
                  Icons.drive_file_rename_outline,
                  size: 18,
                  color: p.inkSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Di chuyển',
                onPressed: onMove,
                icon: Icon(
                  Icons.drive_file_move_outlined,
                  size: 18,
                  color: p.inkSecondary,
                ),
              ),
              if (doc.isImage)
                IconButton(
                  tooltip: 'Tải về máy',
                  onPressed: onDownload,
                  icon: Icon(
                    Icons.download_outlined,
                    size: 18,
                    color: p.inkSecondary,
                  ),
                ),
              IconButton(
                tooltip: 'Xóa tệp',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: p.crimsonInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentGridCard extends StatelessWidget {
  const _DocumentGridCard({
    required this.doc,
    required this.onPrimaryAction,
    required this.onDownload,
    required this.onRename,
    required this.onMove,
    required this.onDelete,
  });

  final PersonalDocument doc;
  final VoidCallback onPrimaryAction;
  final VoidCallback onDownload;
  final VoidCallback onRename;
  final VoidCallback onMove;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: 200,
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPrimaryAction,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        _iconForDocument(doc),
                        size: 20,
                        color: p.primary,
                      ),
                    ),
                    const Spacer(),
                    PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_vert_rounded,
                        size: 16,
                        color: p.inkMuted,
                      ),
                      onSelected: (v) => switch (v) {
                        'download' => onDownload(),
                        'rename' => onRename(),
                        'move' => onMove(),
                        'delete' => onDelete(),
                        _ => null,
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'download',
                          child: Text('Tải về máy'),
                        ),
                        const PopupMenuItem(
                          value: 'rename',
                          child: Text('Đổi tên'),
                        ),
                        const PopupMenuItem(
                          value: 'move',
                          child: Text('Di chuyển...'),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Xóa tệp',
                            style: TextStyle(color: p.crimsonInk),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  doc.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: p.inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  MessageMediaCodec.formatBytes(doc.sizeBytes),
                  style: AppTheme.tabular(
                    TextStyle(fontSize: 11, color: p.inkMuted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
