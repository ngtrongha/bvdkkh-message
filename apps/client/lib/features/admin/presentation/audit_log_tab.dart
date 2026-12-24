import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/models/admin_models.dart';
import '../providers/admin_providers.dart';

String _formatAuditDateTime(DateTime utcOrLocal) {
  final dt = utcOrLocal.toLocal();
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  final ss = dt.second.toString().padLeft(2, '0');
  final dd = dt.day.toString().padLeft(2, '0');
  final mo = dt.month.toString().padLeft(2, '0');
  return '$hh:$mm:$ss $dd/$mo/${dt.year}';
}

String _auditActionTitle(String action) => switch (action) {
  'auth.login' => 'Đăng nhập thành công',
  'auth.login_failed' => 'Đăng nhập thất bại',
  'auth.activate' => 'Kích hoạt tài khoản',
  'auth.activate_failed' => 'Kích hoạt thất bại',
  'auth.logout' => 'Đăng xuất',
  'auth.rate_limited' => 'Giới hạn tần suất đăng nhập',
  'auth.refresh_failed' => 'Làm mới phiên thất bại',
  'auth.refresh_reuse_detected' => 'Phát hiện tái sử dụng Refresh Token',
  'admin.provision_user' => 'Cấp phát tài khoản mới',
  'admin.bulk_provision_users' => 'Nhập hàng loạt tài khoản',
  'admin.update_user' => 'Cập nhật hồ sơ nhân viên',
  'admin.update_user_status' => 'Đổi trạng thái tài khoản',
  'admin.reset_activation_code' => 'Cấp lại mã kích hoạt',
  'admin.revoke_sessions' => 'Thu hồi toàn bộ phiên',
  'admin.create_department' => 'Tạo đơn vị mới',
  'admin.update_department' => 'Cập nhật đơn vị',
  'admin.delete_department' => 'Xóa đơn vị',
  'admin.create_position' => 'Tạo chức vụ mới',
  'admin.update_position' => 'Cập nhật chức vụ',
  'admin.delete_position' => 'Xóa chức vụ',
  'admin.export_audit_logs' => 'Xuất báo cáo Audit Log',
  'admin.verify_audit_chain' => 'Kiểm tra toàn vẹn Audit Log',
  'security.permission_denied' => 'Từ chối quyền truy cập',
  'media.upload_blocked' => 'Chặn tệp tải lên không hợp lệ',
  'media.malware_blocked' => 'ClamAV chặn mã độc',
  'media.download' => 'Tải xuống tệp đính kèm',
  'media.download_denied' => 'Từ chối tải tệp đính kèm',
  'chat.add_members' => 'Thêm thành viên vào phòng',
  'chat.remove_member' => 'Xóa thành viên khỏi phòng',
  'chat.recall_message' => 'Thu hồi tin nhắn',
  'user.update_profile' => 'Cập nhật hồ sơ cá nhân',
  'user.change_password' => 'Đổi mật khẩu',
  'user.change_password_failed' => 'Đổi mật khẩu thất bại',
  'user.update_avatar' => 'Cập nhật ảnh đại diện',
  'user.delete_avatar' => 'Xóa ảnh đại diện',
  'call.token_issued' => 'Khởi tạo cuộc gọi nội bộ',
  'call.room_finished' => 'Kết thúc cuộc gọi nội bộ',
  _ => action,
};

String _prettyJson(String raw) {
  try {
    final decoded = jsonDecode(raw);
    return const JsonEncoder.withIndent('  ').convert(decoded);
  } catch (_) {
    return raw;
  }
}

enum _TimeWindow {
  all('Tất cả', null),
  day1('24 giờ', Duration(hours: 24)),
  day7('7 ngày', Duration(days: 7)),
  day30('30 ngày', Duration(days: 30));

  const _TimeWindow(this.label, this.duration);
  final String label;
  final Duration? duration;
}

class AuditLogTab extends HookConsumerWidget {
  const AuditLogTab({super.key, this.onNotify});

  final void Function(String message, {bool isError})? onNotify;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auditState = ref.watch(auditLogsProvider);
    final ctrl = ref.read(auditLogsProvider.notifier);
    final p = context.palette;

    final searchController = useTextEditingController(
      text: auditState.filter.query,
    );
    final timeWindow = useState<_TimeWindow>(_TimeWindow.all);

    void notify(String msg, {bool isError = false}) {
      if (onNotify != null) {
        onNotify!(msg, isError: isError);
        return;
      }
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

    Future<void> applyQuery({
      String? query,
      AuditCategory? category,
      bool clearCategory = false,
      AuditSeverity? severity,
      bool clearSeverity = false,
      AuditOutcome? outcome,
      bool clearOutcome = false,
      _TimeWindow? window,
    }) async {
      final activeWindow = window ?? timeWindow.value;
      if (window != null) {
        timeWindow.value = window;
      }
      final from = activeWindow.duration == null
          ? null
          : DateTime.now().toUtc().subtract(activeWindow.duration!);
      final nextFilter = auditState.filter.copyWith(
        query: query ?? searchController.text,
        category: category,
        clearCategory: clearCategory,
        severity: severity,
        clearSeverity: clearSeverity,
        outcome: outcome,
        clearOutcome: clearOutcome,
        from: from,
        clearFrom: from == null,
      );
      await ctrl.applyFilter(nextFilter);
    }

    Future<void> handleExport(String format) async {
      try {
        final content = await ctrl.exportLogs(format: format);
        final now = DateTime.now();
        final stamp =
            '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
        final ext = format == 'json' ? 'json' : 'csv';
        final location = await getSaveLocation(
          suggestedName: 'bvdkkh-audit-logs-$stamp.$ext',
        );
        if (location == null) return;
        await File(location.path).writeAsString(content, flush: true);
        notify('Đã xuất báo cáo Audit Log ($ext): ${location.path}');
      } catch (err) {
        notify('Không thể xuất Audit Log: $err', isError: true);
      }
    }

    Future<void> handleVerify() async {
      try {
        final res = await ctrl.verifyIntegrity();
        notify(res.message, isError: !res.valid);
      } catch (err) {
        notify('Kiểm tra toàn vẹn thất bại: $err', isError: true);
      }
    }

    Color severityBg(AuditSeverity sev) => switch (sev) {
      AuditSeverity.critical => p.crimsonSoft,
      AuditSeverity.warning => p.amberSoft,
      AuditSeverity.info => p.primarySoft,
    };

    Color severityFg(AuditSeverity sev) => switch (sev) {
      AuditSeverity.critical => p.crimsonInk,
      AuditSeverity.warning => p.amberInk,
      AuditSeverity.info => p.primary,
    };

    Color severityBorder(AuditSeverity sev) => switch (sev) {
      AuditSeverity.critical => p.crimsonBorder,
      AuditSeverity.warning => p.amberBorder,
      AuditSeverity.info => p.border,
    };

    IconData severityIcon(AuditSeverity sev) => switch (sev) {
      AuditSeverity.critical => Icons.gpp_bad_outlined,
      AuditSeverity.warning => Icons.warning_amber_rounded,
      AuditSeverity.info => Icons.verified_user_outlined,
    };

    Color outcomeFg(AuditOutcome out) => switch (out) {
      AuditOutcome.success => p.leafGreenInk,
      AuditOutcome.failure => p.amberInk,
      AuditOutcome.denied => p.crimsonInk,
    };

    Color outcomeBg(AuditOutcome out) => switch (out) {
      AuditOutcome.success => p.leafGreenSoft,
      AuditOutcome.failure => p.amberSoft,
      AuditOutcome.denied => p.crimsonSoft,
    };

    Future<void> showDetailDialog(AuditLogEntry entry) async {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              Icon(
                severityIcon(entry.severity),
                color: severityFg(entry.severity),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _auditActionTitle(entry.action),
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 580,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _DetailRow(
                    label: 'Seq # / ID',
                    value: '#${entry.seqNo}  •  ${entry.id}',
                  ),
                  _DetailRow(
                    label: 'Thời gian',
                    value: _formatAuditDateTime(entry.createdAt),
                  ),
                  _DetailRow(
                    label: 'Hành động (raw)',
                    value: entry.action,
                  ),
                  _DetailRow(
                    label: 'Phân loại / Mức độ / Kết quả',
                    value:
                        '${entry.category.displayLabel}  •  ${entry.severity.displayLabel}  •  ${entry.outcome.displayLabel}',
                  ),
                  _DetailRow(
                    label: 'Người thực hiện',
                    value: (entry.actorEmployeeCode ?? '').isEmpty
                        ? (entry.actorUserId ?? 'Hệ thống / Ẩn danh')
                        : '${entry.actorEmployeeCode} — ${entry.actorFullName ?? ''}',
                  ),
                  _DetailRow(
                    label: 'Địa chỉ IP',
                    value: entry.actorIp ?? 'Không có',
                  ),
                  _DetailRow(
                    label: 'User-Agent',
                    value: entry.userAgent ?? 'Không có',
                  ),
                  _DetailRow(
                    label: 'Đối tượng',
                    value: entry.targetId == null
                        ? entry.targetType
                        : '${entry.targetType} (${entry.targetId})',
                  ),
                  _DetailRow(
                    label: 'Request ID',
                    value: entry.requestId ?? 'Không có',
                    onCopy: entry.requestId == null
                        ? null
                        : () {
                            Clipboard.setData(
                              ClipboardData(text: entry.requestId!),
                            );
                            notify('Đã sao chép Request ID.');
                          },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Metadata JSON',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.border),
                    ),
                    child: SelectableText(
                      _prettyJson(entry.metadataJson),
                      style: AppTheme.tabular(
                        TextStyle(
                          fontSize: 12,
                          fontFamily: 'Consolas',
                          color: p.inkPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Chuỗi băm SHA-256 (Tamper-Evident)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _HashBox(
                    label: 'prev_hash',
                    value: entry.prevHash,
                    onCopy: () {
                      Clipboard.setData(ClipboardData(text: entry.prevHash));
                      notify('Đã sao chép prev_hash.');
                    },
                  ),
                  const SizedBox(height: 6),
                  _HashBox(
                    label: 'entry_hash',
                    value: entry.entryHash,
                    onCopy: () {
                      Clipboard.setData(ClipboardData(text: entry.entryHash));
                      notify('Đã sao chép entry_hash.');
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
    }

    final verify = auditState.verifyResult;
    final summary = auditState.summary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. 24h KPI strip + Chain Integrity verifier
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _MiniKpi(
                label: 'Sự kiện 24h',
                value: '${summary.total24h}',
                tone: p.primary,
                bg: p.surface,
                border: p.border,
              ),
              _MiniKpi(
                label: 'Cảnh báo',
                value: '${summary.warning24h}',
                tone: p.amberInk,
                bg: summary.warning24h > 0 ? p.amberSoft : p.surface,
                border: summary.warning24h > 0 ? p.amberBorder : p.border,
              ),
              _MiniKpi(
                label: 'Nghiêm trọng',
                value: '${summary.critical24h}',
                tone: p.crimsonInk,
                bg: summary.critical24h > 0 ? p.crimsonSoft : p.surface,
                border: summary.critical24h > 0 ? p.crimsonBorder : p.border,
              ),
              _MiniKpi(
                label: 'Thất bại / Bị chặn',
                value: '${summary.failure24h}',
                tone: summary.failure24h > 0 ? p.crimsonInk : p.leafGreenInk,
                bg: p.surface,
                border: p.border,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: verify == null
                      ? p.surface
                      : (verify.valid ? p.leafGreenSoft : p.crimsonSoft),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: verify == null
                        ? p.border
                        : (verify.valid ? p.leafGreenBorder : p.crimsonBorder),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      verify == null
                          ? Icons.fingerprint_outlined
                          : (verify.valid
                                ? Icons.verified_outlined
                                : Icons.error_outline),
                      size: 18,
                      color: verify == null
                          ? p.primary
                          : (verify.valid ? p.leafGreenInk : p.crimsonInk),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(
                        verify == null
                            ? 'Chuỗi hash SHA-256 chưa kiểm tra'
                            : verify.message,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: verify == null
                              ? p.inkSecondary
                              : (verify.valid ? p.leafGreenInk : p.crimsonInk),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.tonalIcon(
                      onPressed: auditState.isVerifying ? null : handleVerify,
                      icon: auditState.isVerifying
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.security_outlined, size: 15),
                      label: const Text('Kiểm tra toàn vẹn'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 2. Filter bar & exports
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 240,
                  child: TextField(
                    controller: searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (val) => applyQuery(query: val),
                    decoration: InputDecoration(
                      hintText: 'Tìm hành động, IP, nhân viên, request ID...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Xóa từ khóa',
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () {
                                searchController.clear();
                                applyQuery(query: '');
                              },
                            ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 155,
                  child: DropdownButtonFormField<AuditCategory?>(
                    initialValue: auditState.filter.category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Nhóm'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Tất cả nhóm'),
                      ),
                      for (final cat in AuditCategory.values)
                        DropdownMenuItem(
                          value: cat,
                          child: Text(cat.displayLabel),
                        ),
                    ],
                    onChanged: (val) => applyQuery(
                      category: val,
                      clearCategory: val == null,
                    ),
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: DropdownButtonFormField<AuditSeverity?>(
                    initialValue: auditState.filter.severity,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Mức độ'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Tất cả mức'),
                      ),
                      for (final sev in AuditSeverity.values)
                        DropdownMenuItem(
                          value: sev,
                          child: Text(sev.displayLabel),
                        ),
                    ],
                    onChanged: (val) => applyQuery(
                      severity: val,
                      clearSeverity: val == null,
                    ),
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: DropdownButtonFormField<AuditOutcome?>(
                    initialValue: auditState.filter.outcome,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kết quả'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Tất cả KQ'),
                      ),
                      for (final out in AuditOutcome.values)
                        DropdownMenuItem(
                          value: out,
                          child: Text(out.displayLabel),
                        ),
                    ],
                    onChanged: (val) => applyQuery(
                      outcome: val,
                      clearOutcome: val == null,
                    ),
                  ),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final w in _TimeWindow.values)
                      ChoiceChip(
                        label: Text(w.label),
                        selected: timeWindow.value == w,
                        onSelected: (_) => applyQuery(window: w),
                      ),
                  ],
                ),
                if (auditState.filter.hasActiveFilters)
                  TextButton.icon(
                    onPressed: () {
                      searchController.clear();
                      timeWindow.value = _TimeWindow.all;
                      ctrl.resetFilters();
                    },
                    icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                    label: const Text('Đặt lại'),
                  ),
                OutlinedButton.icon(
                  onPressed: auditState.isExporting
                      ? null
                      : () => handleExport('csv'),
                  icon: const Icon(Icons.table_view_outlined, size: 16),
                  label: const Text('Xuất CSV'),
                ),
                OutlinedButton.icon(
                  onPressed: auditState.isExporting
                      ? null
                      : () => handleExport('json'),
                  icon: const Icon(Icons.data_object_outlined, size: 16),
                  label: const Text('Xuất JSON'),
                ),
              ],
            ),
          ),

          if (auditState.errorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: p.crimsonSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.crimsonBorder),
              ),
              child: Text(
                auditState.errorMessage!,
                style: TextStyle(fontSize: 12, color: p.crimsonInk),
              ),
            ),
          ],

          const SizedBox(height: 12),

          // 3. Log entries list
          Expanded(
            child: auditState.isLoading && auditState.entries.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : auditState.entries.isEmpty
                ? Center(
                    child: Text(
                      'Không tìm thấy bản ghi nhật ký phù hợp.',
                      style: TextStyle(color: p.inkSecondary),
                    ),
                  )
                : ListView.separated(
                    itemCount: auditState.entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final entry = auditState.entries[index];
                      final actorLabel = (entry.actorEmployeeCode ?? '').isNotEmpty
                          ? '${entry.actorEmployeeCode} • ${entry.actorFullName ?? ''}'
                          : (entry.actorUserId ?? 'Hệ thống');
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => showDetailDialog(entry),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: entry.severity == AuditSeverity.critical
                                  ? p.crimsonBorder
                                  : p.border,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: severityBg(entry.severity),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: severityBorder(entry.severity),
                                  ),
                                ),
                                child: Icon(
                                  severityIcon(entry.severity),
                                  size: 18,
                                  color: severityFg(entry.severity),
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
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          _auditActionTitle(entry.action),
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: p.inkPrimary,
                                          ),
                                        ),
                                        _Pill(
                                          label: entry.outcome.displayLabel,
                                          fg: outcomeFg(entry.outcome),
                                          bg: outcomeBg(entry.outcome),
                                        ),
                                        _Pill(
                                          label: entry.category.displayLabel,
                                          fg: p.inkSecondary,
                                          bg: p.surfaceSubtle,
                                        ),
                                        Text(
                                          entry.action,
                                          style: AppTheme.tabular(
                                            TextStyle(
                                              fontSize: 11,
                                              fontFamily: 'Consolas',
                                              color: p.inkMuted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Wrap(
                                      spacing: 14,
                                      runSpacing: 4,
                                      children: [
                                        Text(
                                          'Người thực hiện: $actorLabel',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: p.inkSecondary,
                                          ),
                                        ),
                                        if ((entry.actorIp ?? '').isNotEmpty)
                                          Text(
                                            'IP: ${entry.actorIp}',
                                            style: AppTheme.tabular(
                                              TextStyle(
                                                fontSize: 12,
                                                color: p.inkSecondary,
                                              ),
                                            ),
                                          ),
                                        Text(
                                          'Đối tượng: ${entry.targetType}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: p.inkMuted,
                                          ),
                                        ),
                                        if ((entry.requestId ?? '').isNotEmpty)
                                          Text(
                                            'Req: ${entry.requestId!.length > 14 ? '${entry.requestId!.substring(0, 14)}…' : entry.requestId!}',
                                            style: AppTheme.tabular(
                                              TextStyle(
                                                fontSize: 11,
                                                fontFamily: 'Consolas',
                                                color: p.inkMuted,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    _formatAuditDateTime(entry.createdAt),
                                    style: AppTheme.tabular(
                                      TextStyle(
                                        fontSize: 11,
                                        color: p.inkSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '#${entry.seqNo}',
                                    style: AppTheme.tabular(
                                      TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: p.inkMuted,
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
                  ),
          ),

          const SizedBox(height: 10),

          // 4. Footer pagination
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Đang hiển thị ${auditState.entries.length} / ${auditState.total} bản ghi',
                style: AppTheme.tabular(
                  TextStyle(fontSize: 12, color: p.inkSecondary),
                ),
              ),
              if (auditState.hasMore)
                OutlinedButton.icon(
                  onPressed: auditState.isLoading ? null : ctrl.loadMore,
                  icon: auditState.isLoading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more, size: 16),
                  label: const Text('Tải thêm'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({
    required this.label,
    required this.value,
    required this.tone,
    required this.bg,
    required this.border,
  });

  final String label;
  final String value;
  final Color tone;
  final Color bg;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: p.inkSecondary),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: AppTheme.tabular(
              TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: tone,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.fg, required this.bg});

  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: fg),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value, this.onCopy});

  final String label;
  final String value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 170,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: p.inkSecondary,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: AppTheme.tabular(
                TextStyle(fontSize: 12, color: p.inkPrimary),
              ),
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: 'Sao chép',
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: const Icon(Icons.copy_outlined, size: 15),
            ),
        ],
      ),
    );
  }
}

class _HashBox extends StatelessWidget {
  const _HashBox({
    required this.label,
    required this.value,
    required this.onCopy,
  });

  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: p.inkSecondary,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value.isEmpty ? '-' : value,
              style: AppTheme.tabular(
                TextStyle(
                  fontSize: 11,
                  fontFamily: 'Consolas',
                  color: p.inkPrimary,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Sao chép $label',
            visualDensity: VisualDensity.compact,
            onPressed: value.isEmpty ? null : onCopy,
            icon: const Icon(Icons.copy_outlined, size: 14),
          ),
        ],
      ),
    );
  }
}
