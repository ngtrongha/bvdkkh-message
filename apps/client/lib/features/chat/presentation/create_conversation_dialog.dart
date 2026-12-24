import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hospital_brand_widgets.dart';
import '../../../data/remote/hospital_api_client.dart';
import '../../../domain/models/conversation.dart';
import '../../../domain/models/staff_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../providers/chat_providers.dart';

/// Opens a dialog to create a group/department/E2EE conversation with a
/// searchable multi-select staff member picker (excluding the current user).
Future<String?> showCreateConversationDialog({
  required BuildContext context,
  required WidgetRef ref,
  required List<StaffUser> staff,
  String? currentUserId,
  Set<String> initialSelectedUserIds = const <String>{},
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _CreateConversationDialog(
      ref: ref,
      staff: staff,
      currentUserId: currentUserId,
      initialSelectedUserIds: initialSelectedUserIds,
    ),
  );
}

/// Reusable searchable multi-select picker to add new members to an existing
/// group/department/E2EE room. Returns the list of newly selected user IDs.
Future<List<String>?> showAddMembersDialog({
  required BuildContext context,
  required List<StaffUser> staff,
  required Set<String> excludedUserIds,
}) {
  return showDialog<List<String>>(
    context: context,
    builder: (_) => _AddMembersDialog(
      staff: staff,
      excludedUserIds: excludedUserIds,
    ),
  );
}

class _CreateConversationDialog extends StatefulWidget {
  const _CreateConversationDialog({
    required this.ref,
    required this.staff,
    this.currentUserId,
    this.initialSelectedUserIds = const <String>{},
  });

  final WidgetRef ref;
  final List<StaffUser> staff;
  final String? currentUserId;
  final Set<String> initialSelectedUserIds;

  @override
  State<_CreateConversationDialog> createState() =>
      _CreateConversationDialogState();
}

class _CreateConversationDialogState extends State<_CreateConversationDialog> {
  final _titleController = TextEditingController();
  final _searchController = TextEditingController();
  final Set<String> _selectedIds = <String>{};
  ConversationType _type = ConversationType.group;
  bool _isE2ee = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final id in widget.initialSelectedUserIds) {
      if (id.isNotEmpty && id != widget.currentUserId) {
        _selectedIds.add(id);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<StaffUser> _filteredCandidates() {
    final rustCore = widget.ref.read(rustCoreServiceProvider);
    final q = rustCore.normalizeVietnameseForSearch(_searchController.text);
    return widget.staff.where((s) {
      if (widget.currentUserId != null && s.id == widget.currentUserId) {
        return false;
      }
      if (q.isEmpty) return true;
      final hay = rustCore.normalizeVietnameseForSearch(
        '${s.fullName} ${s.employeeCode} ${s.title}',
      );
      return hay.contains(q);
    }).toList();
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Vui lòng nhập tên nhóm hoặc phòng hội chẩn.');
      return;
    }
    if (_type == ConversationType.secretE2ee && _selectedIds.isEmpty) {
      setState(
        () => _error =
            'Chat bí mật (E2EE) cần chọn ít nhất 1 thành viên khác.',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final authNow = widget.ref.read(authControllerProvider);
      final memberIds = _selectedIds.toList();
      String id;
      if (authNow.isLiveServerMode && authNow.accessToken != null) {
        final prefs = widget.ref.read(appPreferencesProvider);
        final created = await widget.ref
            .read(hospitalApiClientProvider)
            .createConversation(
              baseUrl: prefs.lanServerUrl,
              accessToken: authNow.accessToken!,
              convType: _type,
              title: title,
              memberIds: memberIds,
              isE2ee: _isE2ee,
            );
        await widget.ref
            .read(chatRepositoryProvider)
            .upsertServerConversation(created);
        id = created.id;
      } else {
        id = await widget.ref
            .read(chatRepositoryProvider)
            .createLocalConversation(
              type: _type,
              title: title,
              isE2ee: _isE2ee,
            );
      }
      if (mounted) Navigator.of(context).pop(id);
    } on HospitalApiException catch (err) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = err.message;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Không thể tạo phòng: $err';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final candidates = _filteredCandidates();

    return AlertDialog(
      title: const Text('Tạo cuộc trò chuyện mới'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('create_conv_title_field'),
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Tên nhóm / phòng hội chẩn',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ConversationType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Loại phòng'),
              items: const [
                DropdownMenuItem(
                  value: ConversationType.group,
                  child: Text('Nhóm trao đổi / Hội chẩn'),
                ),
                DropdownMenuItem(
                  value: ConversationType.department,
                  child: Text('Nhóm Khoa / Phòng'),
                ),
                DropdownMenuItem(
                  value: ConversationType.secretE2ee,
                  child: Text('Chat bí mật (E2EE)'),
                ),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() {
                    _type = v;
                    _isE2ee = v == ConversationType.secretE2ee;
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Chọn thành viên tham gia',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.inkPrimary,
                    ),
                  ),
                ),
                HospitalMetaTag(
                  label: 'Đã chọn ${_selectedIds.length} thành viên',
                  backgroundColor: _selectedIds.isEmpty
                      ? p.surfaceSubtle
                      : p.primarySoft,
                  foregroundColor: _selectedIds.isEmpty
                      ? p.inkSecondary
                      : p.primary,
                  borderColor: _selectedIds.isEmpty ? p.border : p.primary,
                  tabular: true,
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('create_conv_member_search'),
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Tìm theo tên hoặc mã nhân viên...',
                prefixIcon: Icon(Icons.search_outlined, size: 18),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 220,
              decoration: BoxDecoration(
                color: p.canvas,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: p.canvas,
                child: candidates.isEmpty
                    ? Center(
                        child: Text(
                          'Không tìm thấy nhân viên phù hợp',
                          style: TextStyle(color: p.inkMuted, fontSize: 12),
                        ),
                      )
                    : ListView.separated(
                        itemCount: candidates.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final s = candidates[idx];
                          final checked = _selectedIds.contains(s.id);
                          return CheckboxListTile(
                            dense: true,
                            value: checked,
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selectedIds.add(s.id);
                                } else {
                                  _selectedIds.remove(s.id);
                                }
                              });
                            },
                            secondary: StaffAvatarWidget(
                              userId: s.id,
                              fullName: s.fullName,
                              avatarVersion: s.avatarVersion,
                              size: 32,
                              presence: s.presence,
                              borderRadius: 6,
                            ),
                            title: Text(
                              s.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: p.inkPrimary,
                              ),
                            ),
                            subtitle: Text(
                              '${s.employeeCode}${s.title.isNotEmpty ? " • ${s.title}" : ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: p.inkMuted,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: p.crimsonInk, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          key: const Key('create_conv_submit_btn'),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Tạo phòng'),
        ),
      ],
    );
  }
}

class _AddMembersDialog extends StatefulWidget {
  const _AddMembersDialog({
    required this.staff,
    required this.excludedUserIds,
  });

  final List<StaffUser> staff;
  final Set<String> excludedUserIds;

  @override
  State<_AddMembersDialog> createState() => _AddMembersDialogState();
}

class _AddMembersDialogState extends State<_AddMembersDialog> {
  final _searchController = TextEditingController();
  final Set<String> _selectedIds = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final q = _searchController.text.trim().toLowerCase();
    final candidates = widget.staff.where((s) {
      if (widget.excludedUserIds.contains(s.id)) return false;
      if (q.isEmpty) return true;
      return '${s.fullName} ${s.employeeCode} ${s.title}'
          .toLowerCase()
          .contains(q);
    }).toList();

    return AlertDialog(
      title: const Text('Thêm thành viên vào nhóm'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Tìm theo tên hoặc mã nhân viên...',
                prefixIcon: Icon(Icons.search_outlined, size: 18),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 240,
              decoration: BoxDecoration(
                color: p.canvas,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: p.canvas,
                child: candidates.isEmpty
                    ? Center(
                        child: Text(
                          'Không còn nhân viên khả dụng để thêm',
                          style: TextStyle(color: p.inkMuted, fontSize: 12),
                        ),
                      )
                    : ListView.separated(
                        itemCount: candidates.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final s = candidates[idx];
                          return CheckboxListTile(
                            dense: true,
                            value: _selectedIds.contains(s.id),
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selectedIds.add(s.id);
                                } else {
                                  _selectedIds.remove(s.id);
                                }
                              });
                            },
                            secondary: StaffAvatarWidget(
                              userId: s.id,
                              fullName: s.fullName,
                              avatarVersion: s.avatarVersion,
                              size: 32,
                              presence: s.presence,
                              borderRadius: 6,
                            ),
                            title: Text(
                              s.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: p.inkPrimary,
                              ),
                            ),
                            subtitle: Text(
                              s.employeeCode,
                              style: TextStyle(fontSize: 11, color: p.inkMuted),
                            ),
                          );
                        },
                      ),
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
          onPressed: _selectedIds.isEmpty
              ? null
              : () => Navigator.of(context).pop(_selectedIds.toList()),
          child: Text('Thêm (${_selectedIds.length})'),
        ),
      ],
    );
  }
}
