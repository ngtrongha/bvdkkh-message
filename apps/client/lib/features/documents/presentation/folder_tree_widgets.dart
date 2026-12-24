import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/models/document_models.dart';
import '../../../domain/models/message_media_codec.dart';
import '../providers/documents_providers.dart';

enum FolderTreeAction { createChild, rename, move, delete }

Color quotaBarColor(StorageQuotaInfo quota, HospitalPalette p) {
  if (quota.isCriticalQuota || quota.isOverQuota) return AppTheme.crimsonUrgent;
  if (quota.isNearQuota) return AppTheme.dutyAmber;
  return p.primary;
}

class StorageQuotaCard extends StatelessWidget {
  const StorageQuotaCard({super.key, required this.quota});

  final StorageQuotaInfo quota;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final barColor = quotaBarColor(quota, p);
    final pct = quota.quotaBytes > 0
        ? (quota.usedBytes / quota.quotaBytes * 100).clamp(0, 999)
        : (quota.usedBytes > 0 ? 100 : 0);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: quota.isOverQuota
              ? p.crimsonBorder
              : (quota.isNearQuota ? p.amberBorder : p.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.storage_outlined, size: 16, color: barColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dung lượng lưu trữ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.inkPrimary,
                  ),
                ),
              ),
              Text(
                '${pct.toStringAsFixed(0)}%',
                style: AppTheme.tabular(
                  TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: quota.isOverQuota
                        ? p.crimsonInk
                        : (quota.isNearQuota ? p.amberInk : p.inkSecondary),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: quota.usageRatio,
              minHeight: 6,
              backgroundColor: p.border,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${MessageMediaCodec.formatBytes(quota.usedBytes)} / ${MessageMediaCodec.formatBytes(quota.quotaBytes)}',
            style: AppTheme.tabular(
              TextStyle(fontSize: 12, color: p.inkSecondary),
            ),
          ),
          if (quota.isOverQuota) ...[
            const SizedBox(height: 4),
            Text(
              'Đã vượt hạn mức. Vui lòng xóa bớt tệp hoặc liên hệ CNTT.',
              style: TextStyle(fontSize: 11, color: p.crimsonInk),
            ),
          ] else if (quota.isNearQuota) ...[
            const SizedBox(height: 4),
            Text(
              'Còn trống ${MessageMediaCodec.formatBytes(quota.remainingBytes)}',
              style: AppTheme.tabular(
                TextStyle(fontSize: 11, color: p.amberInk),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class FolderTreePanel extends StatelessWidget {
  const FolderTreePanel({
    super.key,
    required this.state,
    required this.onSelectFolder,
    required this.onToggleExpand,
    required this.onCreateRootFolder,
    required this.onFolderAction,
    this.showQuotaCard = true,
  });

  final DocumentsState state;
  final ValueChanged<String?> onSelectFolder;
  final ValueChanged<String> onToggleExpand;
  final VoidCallback onCreateRootFolder;
  final void Function(PersonalFolder folder, FolderTreeAction action)
  onFolderAction;
  final bool showQuotaCard;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rootCount = state.documents.length;
    final rootSelected = state.selectedFolderId == null;

    return Container(
      color: p.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: p.border)),
            ),
            child: Row(
              children: [
                Icon(Icons.folder_copy_outlined, size: 18, color: p.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tài liệu của tôi',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: p.inkPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Tạo thư mục gốc mới',
                  onPressed: onCreateRootFolder,
                  icon: Icon(
                    Icons.create_new_folder_outlined,
                    size: 18,
                    color: p.primary,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              children: [
                _TreeRowTile(
                  depth: 0,
                  label: 'Tất cả tài liệu',
                  icon: rootSelected
                      ? Icons.folder_open_rounded
                      : Icons.folder_outlined,
                  selected: rootSelected,
                  hasChildren: false,
                  isExpanded: false,
                  fileCount: rootCount,
                  onTap: () => onSelectFolder(null),
                  onToggleExpand: null,
                  onMenuAction: null,
                ),
                const SizedBox(height: 4),
                ..._buildBranch(context, null, 0),
              ],
            ),
          ),
          if (showQuotaCard)
            Padding(
              padding: const EdgeInsets.all(12),
              child: StorageQuotaCard(quota: state.quota),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildBranch(
    BuildContext context,
    String? parentId,
    int depth,
  ) {
    final children = state.subfoldersOf(parentId);
    final widgets = <Widget>[];
    for (final folder in children) {
      final hasChildren = state.subfoldersOf(folder.id).isNotEmpty;
      final isExpanded = state.expandedFolderIds.contains(folder.id);
      final isSelected = state.selectedFolderId == folder.id;
      final count = state.totalFileCountInSubtree(folder.id);

      widgets.add(
        _TreeRowTile(
          key: ValueKey('tree-folder-${folder.id}'),
          depth: depth + 1,
          label: folder.name,
          icon: isSelected || isExpanded
              ? Icons.folder_open_rounded
              : Icons.folder_outlined,
          selected: isSelected,
          hasChildren: hasChildren,
          isExpanded: isExpanded,
          fileCount: count,
          onTap: () => onSelectFolder(folder.id),
          onToggleExpand: hasChildren ? () => onToggleExpand(folder.id) : null,
          onMenuAction: (action) => onFolderAction(folder, action),
        ),
      );
      if (hasChildren && isExpanded) {
        widgets.addAll(_buildBranch(context, folder.id, depth + 1));
      }
    }
    return widgets;
  }
}

class _TreeRowTile extends StatelessWidget {
  const _TreeRowTile({
    super.key,
    required this.depth,
    required this.label,
    required this.icon,
    required this.selected,
    required this.hasChildren,
    required this.isExpanded,
    required this.fileCount,
    required this.onTap,
    required this.onToggleExpand,
    required this.onMenuAction,
  });

  final int depth;
  final String label;
  final IconData icon;
  final bool selected;
  final bool hasChildren;
  final bool isExpanded;
  final int fileCount;
  final VoidCallback onTap;
  final VoidCallback? onToggleExpand;
  final ValueChanged<FolderTreeAction>? onMenuAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final leftIndent = 8.0 + depth * 16.0;

    return GestureDetector(
      onSecondaryTapDown: onMenuAction == null
          ? null
          : (details) async {
              final chosen = await showMenu<FolderTreeAction>(
                context: context,
                position: RelativeRect.fromLTRB(
                  details.globalPosition.dx,
                  details.globalPosition.dy,
                  details.globalPosition.dx,
                  details.globalPosition.dy,
                ),
                items: _menuItems(p),
              );
              if (chosen != null) onMenuAction!(chosen);
            },
      child: Material(
        color: selected ? p.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: EdgeInsets.only(left: leftIndent, right: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: hasChildren
                        ? InkWell(
                            borderRadius: BorderRadius.circular(4),
                            onTap: onToggleExpand,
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
                    icon,
                    size: 17,
                    color: selected ? p.primary : p.inkSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected ? p.primary : p.inkPrimary,
                      ),
                    ),
                  ),
                  if (fileCount > 0) ...[
                    const SizedBox(width: 4),
                    Text(
                      '$fileCount',
                      style: AppTheme.tabular(
                        TextStyle(fontSize: 11, color: p.inkMuted),
                      ),
                    ),
                  ],
                  if (onMenuAction != null)
                    PopupMenuButton<FolderTreeAction>(
                      tooltip: 'Thao tác thư mục',
                      padding: EdgeInsets.zero,
                      iconSize: 16,
                      icon: Icon(
                        Icons.more_vert_rounded,
                        size: 16,
                        color: p.inkMuted,
                      ),
                      onSelected: onMenuAction,
                      itemBuilder: (_) => _menuItems(p),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<PopupMenuEntry<FolderTreeAction>> _menuItems(HospitalPalette p) {
    return [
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
        child: Text('Xóa thư mục', style: TextStyle(color: p.crimsonInk)),
      ),
    ];
  }
}
