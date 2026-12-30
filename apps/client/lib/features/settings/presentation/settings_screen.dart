import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/config/app_build_info.dart';
import '../../../core/services/app_storage_paths.dart';
import '../../../core/services/avatar_picker_service.dart';
import '../../../core/services/client_log_service.dart';
import '../../../core/services/desktop_notification_service.dart';
import '../../../core/services/desktop_system_service.dart';
import '../../../core/services/sound_alert_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hospital_brand_widgets.dart';
import '../../../domain/models/call_models.dart';
import '../../../domain/models/staff_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../../call/providers/call_providers.dart';
import '../../chat/providers/chat_providers.dart';
import '../../chat/providers/media_providers.dart';
import '../../updater/providers/updater_providers.dart';
import '../providers/settings_providers.dart';

class SettingsScreen extends HookConsumerWidget {
  const SettingsScreen({super.key});

  static const List<({IconData icon, String label})> _categories = [
    (icon: Icons.badge_outlined, label: 'Hồ sơ & Ca trực'),
    (icon: Icons.tune_outlined, label: 'Giao diện & Tin nhắn'),
    (icon: Icons.notifications_active_outlined, label: 'Thông báo & Khẩn cấp'),
    (icon: Icons.headset_mic_outlined, label: 'Âm thanh & Cuộc gọi'),
    (icon: Icons.shield_outlined, label: 'Bảo mật & Khóa nhanh'),
    (icon: Icons.lan_outlined, label: 'Mạng LAN & Lưu trữ'),
    (icon: Icons.system_update_alt_outlined, label: 'Hệ thống & Cập nhật'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sectionIndex = useState(0);
    final settings = ref.watch(settingsControllerProvider);
    final settingsCtrl = ref.read(settingsControllerProvider.notifier);
    final auth = ref.watch(authControllerProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final rustInfo = ref.watch(rustCoreServiceProvider).ping();

    final serverUrlController = useTextEditingController(
      text: settings.lanServerUrl,
    );
    final githubRepoController = useTextEditingController(
      text: settings.githubUpdateRepo,
    );
    final profileNameController = useTextEditingController(
      text: auth.user?.fullName ?? '',
    );
    final profileTitleController = useTextEditingController(
      text: auth.user?.title ?? '',
    );
    final currentPasswordController = useTextEditingController();
    final newPasswordController = useTextEditingController();
    final confirmPasswordController = useTextEditingController();
    final isSavingProfile = useState(false);
    final isChangingPassword = useState(false);
    final healthChecking = useState(false);
    final healthStatus = useState<({bool ok, String message, Map<String, String> components})?>(null);
    final isResyncing = useState(false);

    useEffect(() {
      if (auth.user != null) {
        profileNameController.text = auth.user!.fullName;
        profileTitleController.text = auth.user!.title;
      }
      return null;
    }, [auth.user?.id, auth.user?.fullName, auth.user?.title]);

    useEffect(() {
      if (serverUrlController.text != settings.lanServerUrl) {
        serverUrlController.text = settings.lanServerUrl;
      }
      return null;
    }, [settings.lanServerUrl]);

    useEffect(() {
      if (githubRepoController.text != settings.githubUpdateRepo) {
        githubRepoController.text = settings.githubUpdateRepo;
      }
      return null;
    }, [settings.githubUpdateRepo]);

    final p = context.palette;
    final canvasColor = p.canvas;
    final surfaceColor = p.surface;
    final primaryColor = p.primary;
    final inkPrimary = p.inkPrimary;
    final inkSecondary = p.inkSecondary;
    final inkMuted = p.inkMuted;

    void showMessage(String message) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
    }

    Future<String?> showPinSetupDialog() {
      return showDialog<String>(
        context: context,
        builder: (_) => _PinSetupDialog(
          isUpdate: settings.quickLockPin.isNotEmpty,
        ),
      );
    }

    Future<void> checkServerHealth() async {
      final url = serverUrlController.text.trim();
      if (url.isEmpty) {
        healthStatus.value = (
          ok: false,
          message: 'Vui lòng nhập địa chỉ máy chủ LAN.',
          components: const <String, String>{},
        );
        return;
      }
      healthChecking.value = true;
      healthStatus.value = null;
      final sw = Stopwatch()..start();
      final api = ref.read(hospitalApiClientProvider);
      api.pinnedCaPem ??= await prefs.loadPinnedCaPem();
      final report = await api.fetchServerHealth(url);
      sw.stop();
      if (!context.mounted) return;
      healthChecking.value = false;
      healthStatus.value = (report != null && report.ok)
          ? (
              ok: true,
              message:
                  'Kết nối máy chủ LAN ổn định (${sw.elapsedMilliseconds} ms).',
              components: report.components,
            )
          : (
              ok: false,
              message:
                  'Không phản hồi từ máy chủ nội bộ (${sw.elapsedMilliseconds} ms).',
              components: report?.components ?? const <String, String>{},
            );
    }

    Widget buildProfileSection() {
      final user = auth.user;
      final roleLabel = user?.positionName.isNotEmpty == true
          ? user!.positionName
          : switch (user?.role) {
              UserRole.admin => 'Quản trị viên CNTT',
              UserRole.departmentHead => 'Trưởng / Phó khoa',
              UserRole.doctor => 'Bác sĩ',
              UserRole.nurse => 'Điều dưỡng',
              _ => 'Nhân viên bệnh viện',
            };
      final deviceId = prefs.getOrCreateDeviceId();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(
            title: 'Hồ sơ & Ca trực',
            subtitle:
                'Thông tin tài khoản được cấp phát tập trung bởi Phòng CNTT, ảnh đại diện và trạng thái trực hiện tại',
          ),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StaffAvatarWidget(
                      userId: user?.id ?? '',
                      fullName: user?.fullName ?? 'B',
                      avatarVersion: user?.avatarVersion ?? 0,
                      size: 64,
                      presence: user?.presence,
                      dotBorderColor: p.surface,
                      backgroundColor: AppTheme.primaryBlue,
                      foregroundColor: Colors.white,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.fullName ?? 'Nhân viên bệnh viện',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${user?.title ?? ""} • $roleLabel',
                            style: TextStyle(fontSize: 13, color: inkSecondary),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              HospitalMetaTag(
                                label: user?.employeeCode ?? '',
                                tabular: true,
                              ),
                              if (user != null) ...[
                                ShiftPresenceBadge(user.presence),
                                HospitalMetaTag(
                                  label:
                                      'Phạm vi xem: ${user.effectiveVisibilityScope.label}',
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                key: const Key('change_avatar_button'),
                                onPressed: () async {
                                  final picked = await ref
                                      .read(avatarPickerServiceProvider)
                                      .pickImage();
                                  if (picked == null || !context.mounted) {
                                    return;
                                  }
                                  final err = await ref
                                      .read(authControllerProvider.notifier)
                                      .uploadMyAvatar(picked);
                                  if (!context.mounted) return;
                                  showMessage(
                                    err ?? 'Đã cập nhật ảnh đại diện.',
                                  );
                                },
                                icon: const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 16,
                                ),
                                label: const Text('Đổi ảnh đại diện'),
                              ),
                              if ((user?.avatarVersion ?? 0) > 0)
                                TextButton.icon(
                                  key: const Key('remove_avatar_button'),
                                  onPressed: () async {
                                    final err = await ref
                                        .read(authControllerProvider.notifier)
                                        .deleteMyAvatar();
                                    if (!context.mounted) return;
                                    showMessage(
                                      err ?? 'Đã xóa ảnh đại diện.',
                                    );
                                  },
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 16,
                                    color: p.crimsonInk,
                                  ),
                                  label: Text(
                                    'Xóa ảnh',
                                    style: TextStyle(
                                      color: p.crimsonInk,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 16),
                Text(
                  'Trạng thái trực ca',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hiển thị cho đồng nghiệp trong danh bạ Khoa/Phòng và danh sách phòng hội chẩn',
                  style: TextStyle(fontSize: 12, color: inkMuted),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in [
                      (
                        status: PresenceStatus.online,
                        label: 'Trực tuyến',
                        dot: p.leafGreenDot,
                      ),
                      (
                        status: PresenceStatus.onDuty,
                        label: 'Đang trực ca',
                        dot: p.amberDot,
                      ),
                      (
                        status: PresenceStatus.busy,
                        label: 'Bận',
                        dot: p.crimsonDot,
                      ),
                      (
                        status: PresenceStatus.offline,
                        label: 'Ngoại tuyến',
                        dot: p.inkMuted,
                      ),
                    ])
                      HospitalFilterChip(
                        label: item.label,
                        selected: user?.presence == item.status,
                        dotColor: item.dot,
                        onTap: () {
                          ref
                              .read(authControllerProvider.notifier)
                              .updatePresence(item.status);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Thông tin cá nhân',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Cập nhật tên hiển thị và chức danh chuyên môn của bạn trong danh bạ bệnh viện',
                  style: TextStyle(fontSize: 12, color: inkMuted),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('profile_full_name_field'),
                  controller: profileNameController,
                  decoration: const InputDecoration(
                    labelText: 'Họ và tên',
                    prefixIcon: Icon(Icons.person_outline, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('profile_title_field'),
                  controller: profileTitleController,
                  decoration: const InputDecoration(
                    labelText: 'Chức danh',
                    hintText: 'VD: Bác sĩ điều trị, Điều dưỡng trưởng',
                    prefixIcon: Icon(Icons.work_outline, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    key: const Key('save_profile_button'),
                    onPressed: isSavingProfile.value
                        ? null
                        : () async {
                            isSavingProfile.value = true;
                            final err = await ref
                                .read(authControllerProvider.notifier)
                                .updateMyProfile(
                                  fullName: profileNameController.text,
                                  title: profileTitleController.text,
                                );
                            if (!context.mounted) return;
                            isSavingProfile.value = false;
                            showMessage(err ?? 'Đã lưu thông tin cá nhân.');
                          },
                    icon: const Icon(Icons.save_outlined, size: 16),
                    label: const Text('Lưu thông tin cá nhân'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Đổi mật khẩu đăng nhập',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Mật khẩu mới yêu cầu tối thiểu 8 ký tự để bảo đảm an toàn tài khoản nội bộ',
                  style: TextStyle(fontSize: 12, color: inkMuted),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('current_password_field'),
                  controller: currentPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mật khẩu hiện tại',
                    prefixIcon: Icon(Icons.lock_outline, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('new_password_field'),
                  controller: newPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mật khẩu mới (≥ 8 ký tự)',
                    prefixIcon: Icon(Icons.lock_reset_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('confirm_new_password_field'),
                  controller: confirmPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Nhập lại mật khẩu mới',
                    prefixIcon: Icon(Icons.check_circle_outline, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    key: const Key('change_password_button'),
                    onPressed: isChangingPassword.value
                        ? null
                        : () async {
                            if (newPasswordController.text !=
                                confirmPasswordController.text) {
                              showMessage('Hai lần nhập mật khẩu mới chưa khớp.');
                              return;
                            }
                            isChangingPassword.value = true;
                            final err = await ref
                                .read(authControllerProvider.notifier)
                                .changeMyPassword(
                                  currentPassword:
                                      currentPasswordController.text,
                                  newPassword: newPasswordController.text,
                                );
                            if (!context.mounted) return;
                            isChangingPassword.value = false;
                            if (err == null) {
                              currentPasswordController.clear();
                              newPasswordController.clear();
                              confirmPasswordController.clear();
                              showMessage('Đã đổi mật khẩu đăng nhập.');
                            } else {
                              showMessage(err);
                            }
                          },
                    icon: const Icon(Icons.key_outlined, size: 16),
                    label: const Text('Đổi mật khẩu'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phiên làm việc máy trạm',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _DiagnosticRow(
                  label: 'Chế độ kết nối',
                  value: auth.isLiveServerMode
                      ? 'Máy chủ LAN trực tuyến'
                      : 'Chế độ xem trước ngoại tuyến',
                ),
                const SizedBox(height: 8),
                _DiagnosticRow(
                  label: 'Mã thiết bị (Device ID)',
                  value: deviceId,
                  tabular: true,
                ),
                const SizedBox(height: 8),
                const _DiagnosticRow(
                  label: 'Chính sách tài khoản',
                  value: 'Cấp phát tập trung CNTT • Không dùng Google OAuth',
                ),
              ],
            ),
          ),
        ],
      );
    }

    Widget buildAppearanceSection() {
      final scaleOptions = const [
        (value: 0.9, label: '90%'),
        (value: 1.0, label: '100%'),
        (value: 1.15, label: '115%'),
        (value: 1.25, label: '125%'),
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(
            title: 'Giao diện & Tin nhắn',
            subtitle:
                'Điều chỉnh nền sáng/tối phù hợp ca ngày hoặc trực đêm, cỡ chữ và thao tác gửi tin',
          ),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chế độ hiển thị',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Chế độ Tối dùng tông trung tính dịu mắt cho màn hình trực đêm tại khoa',
                  style: TextStyle(fontSize: 12, color: inkMuted),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'light',
                      icon: Icon(Icons.light_mode_outlined, size: 16),
                      label: Text('Sáng'),
                    ),
                    ButtonSegment(
                      value: 'dark',
                      icon: Icon(Icons.dark_mode_outlined, size: 16),
                      label: Text('Tối'),
                    ),
                    ButtonSegment(
                      value: 'system',
                      icon: Icon(Icons.desktop_windows_outlined, size: 16),
                      label: Text('Hệ thống'),
                    ),
                  ],
                  selected: {settings.themeModeName},
                  onSelectionChanged: (sel) =>
                      settingsCtrl.setThemeModeName(sel.first),
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 16),
                Text(
                  'Cỡ chữ nội dung tin nhắn',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final opt in scaleOptions)
                      HospitalFilterChip(
                        label: opt.label,
                        selected:
                            (settings.messageFontScale - opt.value).abs() < 0.03,
                        onTap: () =>
                            settingsCtrl.setMessageFontScale(opt.value),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: canvasColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 420),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.border),
                          ),
                          child: Text(
                            'Đã nhận kết quả xét nghiệm máu bệnh nhân giường 12.',
                            style: TextStyle(
                              fontSize: 14 * settings.messageFontScale,
                              height: 1.45,
                              color: inkPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 420),
                          decoration: BoxDecoration(
                            color: p.crimsonSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.crimsonBorder),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Stack(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    12,
                                    8,
                                  ),
                                  child: Text(
                                    'Hội chẩn khẩn cấp ca đột quỵ phòng 302.',
                                    style: TextStyle(
                                      fontSize: 14 * settings.messageFontScale,
                                      height: 1.45,
                                      fontWeight: FontWeight.w500,
                                      color: p.inkPrimary,
                                    ),
                                  ),
                                ),
                                const Positioned(
                                  left: 0,
                                  top: 0,
                                  bottom: 0,
                                  width: 3,
                                  child: ColoredBox(
                                    color: AppTheme.crimsonUrgent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  value: settings.compactConversationList,
                  onChanged: settingsCtrl.setCompactConversationList,
                  title: const Text(
                    'Mật độ danh sách thu gọn',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Hiển thị nhiều phòng trực hơn trên cùng một chiều cao màn hình',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: settings.enterToSend,
                  onChanged: settingsCtrl.setEnterToSend,
                  title: const Text(
                    'Nhấn Enter để gửi tin nhắn',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    settings.enterToSend
                        ? 'Đang bật: Enter để gửi nhanh'
                        : 'Đang tắt: Enter xuống dòng, dùng Ctrl+Enter để gửi',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: settings.showRoomInfoByDefault,
                  onChanged: settingsCtrl.setShowRoomInfoByDefault,
                  title: const Text(
                    'Mở sẵn bảng Thông tin phòng',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Tự hiển thị cột bảo mật kênh và phím tắt khi màn hình rộng',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    Widget buildNotificationsSection() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(
            title: 'Thông báo & Khẩn cấp',
            subtitle:
                'Ưu tiên cảnh báo hội chẩn cấp cứu và bảo vệ quyền riêng tư thông tin bệnh nhân trên màn hình',
          ),
          _SettingsCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  value: settings.desktopNotificationsEnabled,
                  onChanged: settingsCtrl.setDesktopNotificationsEnabled,
                  title: const Text(
                    'Thông báo màn hình máy tính',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Bật thông báo Windows khi có tin nhắn hoặc yêu cầu hội chẩn mới',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: settings.messageSoundEnabled,
                  onChanged: settingsCtrl.setMessageSoundEnabled,
                  title: const Text(
                    'Âm thanh tin nhắn mới',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Phát âm báo ngắn khi nhận tin nhắn thông thường',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  key: const Key('hide_preview_switch'),
                  value: settings.hideMessagePreview,
                  onChanged: settingsCtrl.setHideMessagePreview,
                  title: const Text(
                    'Ẩn nội dung tin nhắn trên thông báo',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Khuyến nghị tại quầy tiếp đón và máy dùng chung để tránh lộ thông tin bệnh nhân',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Material(
            color: p.crimsonSoft,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: p.crimsonBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
              children: [
                SwitchListTile(
                  value: settings.urgentBypassMute,
                  onChanged: settingsCtrl.setUrgentBypassMute,
                  activeThumbColor: AppTheme.crimsonUrgent,
                  title: Text(
                    'Cảnh báo khẩn cấp vượt chế độ Im lặng',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.inkPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Tin nhắn Khẩn / Báo động cấp cứu vẫn phát chuông kể cả trong giờ nghỉ ca',
                    style: TextStyle(fontSize: 12, color: inkSecondary),
                  ),
                ),
                Divider(color: p.crimsonBorder),
                SwitchListTile(
                  value: settings.urgentRepeatAlert,
                  onChanged: settingsCtrl.setUrgentRepeatAlert,
                  activeThumbColor: AppTheme.crimsonUrgent,
                  title: Text(
                    'Nhắc lại chuông khi còn tin khẩn chưa đọc',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.inkPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Tránh bỏ sót yêu cầu hội chẩn gấp trong môi trường trực bận rộn',
                    style: TextStyle(fontSize: 12, color: inkSecondary),
                  ),
                ),
              ],
            ),
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await ref
                        .read(soundAlertServiceProvider)
                        .playMessageChime(settings);
                    await ref
                        .read(desktopNotificationServiceProvider)
                        .showTestNotification(settings);
                    showMessage('Đã phát âm báo và gửi thông báo thử.');
                  },
                  icon: const Icon(
                    Icons.notifications_active_outlined,
                    size: 16,
                  ),
                  label: const Text('Thử thông báo & âm báo'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await ref
                        .read(soundAlertServiceProvider)
                        .playUrgentAlert(settings);
                    showMessage('Đã phát âm thanh cảnh báo khẩn.');
                  },
                  icon: const Icon(Icons.warning_amber_outlined, size: 16),
                  label: const Text('Thử âm thanh khẩn'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final sound = ref.read(soundAlertServiceProvider);
                    await sound.startCallRingtone(settings);
                    await Future<void>.delayed(const Duration(seconds: 3));
                    await sound.stopCallRingtone();
                  },
                  icon: const Icon(Icons.ring_volume_outlined, size: 16),
                  label: const Text('Thử chuông cuộc gọi'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.quietHoursEnabled,
                  onChanged: settingsCtrl.setQuietHoursEnabled,
                  title: const Text(
                    'Giờ nghỉ ca (Không làm phiền)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Tạm tắt âm báo tin nhắn thường ngoài khung giờ trực',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 180,
                      child: DropdownButtonFormField<int>(
                        key: ValueKey('quiet_start_${settings.quietStartHour}'),
                        initialValue: settings.quietStartHour,
                        decoration: const InputDecoration(labelText: 'Bắt đầu'),
                        items: [
                          for (var h = 0; h < 24; h++)
                            DropdownMenuItem(
                              value: h,
                              child: Text('${h.toString().padLeft(2, '0')}:00'),
                            ),
                        ],
                        onChanged: settings.quietHoursEnabled
                            ? (v) {
                                if (v != null) settingsCtrl.setQuietStartHour(v);
                              }
                            : null,
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: DropdownButtonFormField<int>(
                        key: ValueKey('quiet_end_${settings.quietEndHour}'),
                        initialValue: settings.quietEndHour,
                        decoration: const InputDecoration(labelText: 'Kết thúc'),
                        items: [
                          for (var h = 0; h < 24; h++)
                            DropdownMenuItem(
                              value: h,
                              child: Text('${h.toString().padLeft(2, '0')}:00'),
                            ),
                        ],
                        onChanged: settings.quietHoursEnabled
                            ? (v) {
                                if (v != null) settingsCtrl.setQuietEndHour(v);
                              }
                            : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    Widget buildCallsSection() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(
            title: 'Âm thanh & Cuộc gọi LAN',
            subtitle:
                'Cấu hình mặc định cho cuộc gọi thoại, video hội chẩn và chia sẻ màn hình qua LiveKit SFU nội bộ',
          ),
          _SettingsCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  value: settings.autoMuteOnGroupCall,
                  onChanged: settingsCtrl.setAutoMuteOnGroupCall,
                  title: const Text(
                    'Tự động tắt micro khi vào cuộc gọi nhóm',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Giảm tạp âm khi tham gia giao ban hoặc hội chẩn nhiều khoa',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: settings.autoCameraOffOnCall,
                  onChanged: settingsCtrl.setAutoCameraOffOnCall,
                  title: const Text(
                    'Tự động tắt camera khi bắt đầu cuộc gọi',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Chủ động kiểm soát quyền riêng tư không gian phòng khám trước khi bật hình',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: settings.callRingtoneEnabled,
                  onChanged: settingsCtrl.setCallRingtoneEnabled,
                  title: const Text(
                    'Đổ chuông cuộc gọi đến',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Phát tín hiệu âm thanh khi có cuộc gọi nội bộ tới máy trạm',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: settings.noiseSuppressionEnabled,
                  onChanged: settingsCtrl.setNoiseSuppressionEnabled,
                  title: const Text(
                    'Khử tiếng ồn nền bệnh viện',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Ưu tiên lọc tiếng máy thở, thiết bị y tế và tiếng ồn hành lang',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chất lượng hình ảnh video / hội chẩn',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Đề xuất 1080p khi chia sẻ màn hình xem phim X-Quang hoặc CT trong mạng LAN tốc độ cao',
                  style: TextStyle(fontSize: 12, color: inkMuted),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<CallVideoQuality>(
                  key: ValueKey('video_quality_${settings.videoQuality.wireValue}'),
                  initialValue: settings.videoQuality,
                  decoration: const InputDecoration(
                    labelText: 'Độ phân giải mặc định',
                  ),
                  items: [
                    for (final q in CallVideoQuality.values)
                      DropdownMenuItem(value: q, child: Text(q.label)),
                  ],
                  onChanged: (v) {
                    if (v != null) settingsCtrl.setVideoQuality(v);
                  },
                ),
              ],
            ),
          ),
        ],
      );
    }

    Widget buildSecuritySection() {
      const lockOptions = [1, 5, 10, 15, 30, 60];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(
            title: 'Bảo mật & Khóa nhanh',
            subtitle:
                'Tuân thủ chính sách Bảo mật Mức 1 cho máy trạm bệnh viện dùng chung theo ca trực',
          ),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tự động khóa khi không thao tác',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tự khóa màn hình ứng dụng nếu không có thao tác chuột trên máy trạm',
                  style: TextStyle(fontSize: 12, color: inkMuted),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: ValueKey('auto_lock_${settings.autoLockMinutes}'),
                  initialValue: lockOptions.contains(settings.autoLockMinutes)
                      ? settings.autoLockMinutes
                      : 15,
                  decoration: const InputDecoration(
                    labelText: 'Thời gian chờ tự khóa',
                  ),
                  items: [
                    for (final m in lockOptions)
                      DropdownMenuItem(value: m, child: Text('$m phút')),
                  ],
                  onChanged: (v) {
                    if (v != null) settingsCtrl.setAutoLockMinutes(v);
                  },
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                SwitchListTile(
                  key: const Key('quick_lock_pin_switch'),
                  contentPadding: EdgeInsets.zero,
                  value: settings.quickLockPinEnabled,
                  onChanged: (enable) async {
                    if (!enable) {
                      await settingsCtrl.setQuickLockPin(enabled: false);
                      showMessage('Đã tắt yêu cầu mã PIN khi mở khóa.');
                      return;
                    }
                    if (settings.quickLockPin.isEmpty) {
                      final newPin = await showPinSetupDialog();
                      if (newPin != null) {
                        await settingsCtrl.setQuickLockPin(
                          enabled: true,
                          pin: newPin,
                        );
                        showMessage('Đã bật mã PIN khóa nhanh.');
                      }
                    } else {
                      await settingsCtrl.setQuickLockPin(enabled: true);
                      showMessage('Đã bật yêu cầu mã PIN khi mở khóa.');
                    }
                  },
                  title: const Text(
                    'Yêu cầu mã PIN cục bộ khi mở khóa',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    settings.quickLockPinEnabled &&
                            settings.quickLockPin.isNotEmpty
                        ? 'Đang bảo vệ màn hình khóa bằng mã PIN (${settings.quickLockPin.length} chữ số)'
                        : 'Chưa bật mã PIN. Nên bật khi sử dụng máy tính tại phòng trực chung',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final newPin = await showPinSetupDialog();
                    if (newPin != null) {
                      await settingsCtrl.setQuickLockPin(
                        enabled: true,
                        pin: newPin,
                      );
                      showMessage('Đã cập nhật mã PIN khóa nhanh.');
                    }
                  },
                  icon: const Icon(Icons.pin_outlined, size: 16),
                  label: Text(
                    settings.quickLockPin.isEmpty
                        ? 'Thiết lập mã PIN'
                        : 'Đổi mã PIN',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('keep_signed_in_settings_switch'),
                  value: settings.keepSignedIn,
                  onChanged: settingsCtrl.setKeepSignedIn,
                  title: const Text(
                    'Duy trì phiên đăng nhập',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Tự động khôi phục phiên làm việc khi mở lại ứng dụng (nên tắt trên máy trực dùng chung)',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tài khoản & mật khẩu đã lưu',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              settings.rememberCredentials &&
                                      settings.savedEmployeeCode.isNotEmpty
                                  ? 'Đang lưu thông tin đăng nhập cho ${settings.savedEmployeeCode} (mã hóa AES-256 cục bộ)'
                                  : 'Chưa lưu tài khoản & mật khẩu trên máy này',
                              style: TextStyle(fontSize: 12, color: inkMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        key: const Key('settings_clear_saved_creds_btn'),
                        onPressed:
                            (settings.rememberCredentials &&
                                settings.savedEmployeeCode.isNotEmpty)
                            ? () async {
                                await settingsCtrl.clearSavedCredentials();
                                showMessage(
                                  'Đã xóa thông tin đăng nhập đã lưu trên máy này.',
                                );
                              }
                            : null,
                        icon: const Icon(Icons.key_off_outlined, size: 16),
                        label: const Text('Xóa mật khẩu đã lưu'),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: settings.wipeLocalDataOnShiftLogout,
                  onChanged: settingsCtrl.setWipeLocalDataOnShiftLogout,
                  title: const Text(
                    'Xóa cache SQLite & bản nháp khi đăng xuất đổi ca',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Vẫn giữ nguyên địa chỉ máy chủ LAN và Device ID cho ca trực kế tiếp',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: settings.confirmBeforeUrgentSend,
                  onChanged: settingsCtrl.setConfirmBeforeUrgentSend,
                  title: const Text(
                    'Hỏi xác nhận trước khi gửi Tin nhắn Khẩn',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Tránh bấm nhầm chế độ cảnh báo cấp cứu khi gửi thông tin thông thường',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: () =>
                      ref.read(authControllerProvider.notifier).lockWorkspace(),
                  icon: const Icon(Icons.lock_clock_outlined, size: 16),
                  label: const Text('Khóa nhanh ngay (Ctrl+L)'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.crimsonInk,
                    side: BorderSide(color: p.crimsonBorder),
                  ),
                  onPressed: () => ref
                      .read(authControllerProvider.notifier)
                      .signOutForShiftChange(),
                  icon: const Icon(Icons.logout_outlined, size: 16),
                  label: const Text('Đăng xuất đổi ca'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    Widget buildNetworkSection() {
      const downloadOptions = [
        (mb: 0, label: 'Tắt tự động tải'),
        (mb: 5, label: '≤ 5 MB'),
        (mb: 15, label: '≤ 15 MB'),
        (mb: 50, label: '≤ 50 MB'),
      ];
      final deviceId = prefs.getOrCreateDeviceId();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(
            title: 'Mạng LAN & Lưu trữ cục bộ',
            subtitle:
                'Địa chỉ máy chủ nội bộ bệnh viện, giới hạn tải tệp tự động và công cụ chẩn đoán',
          ),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: serverUrlController,
                  decoration: const InputDecoration(
                    labelText: 'Địa chỉ máy chủ API nội bộ (LAN)',
                    hintText: 'https://chat.bvdkkh.local',
                    prefixIcon: Icon(Icons.dns_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: healthChecking.value
                          ? null
                          : checkServerHealth,
                      icon: healthChecking.value
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.network_check_outlined, size: 16),
                      label: const Text('Kiểm tra kết nối'),
                    ),
                    FilledButton.icon(
                      onPressed: () async {
                        final next = serverUrlController.text.trim();
                        if (next.isEmpty) return;
                        await settingsCtrl.setLanServerUrl(next);
                        showMessage('Đã lưu địa chỉ máy chủ LAN: $next');
                      },
                      icon: const Icon(Icons.save_outlined, size: 16),
                      label: const Text('Lưu địa chỉ'),
                    ),
                  ],
                ),
                if (healthStatus.value != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: healthStatus.value!.ok
                          ? p.leafGreenSoft
                          : p.crimsonSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: healthStatus.value!.ok
                            ? p.leafGreenBorder
                            : p.crimsonBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          healthStatus.value!.ok
                              ? Icons.check_circle_outline
                              : Icons.error_outline,
                          size: 16,
                          color: healthStatus.value!.ok
                              ? p.leafGreenInk
                              : p.crimsonInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            healthStatus.value!.message,
                            style: TextStyle(
                              fontSize: 12,
                              color: healthStatus.value!.ok
                                  ? p.leafGreenInk
                                  : p.crimsonInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (healthStatus.value!.components.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry
                            in healthStatus.value!.components.entries)
                          _InfraComponentBadge(
                            name: entry.key,
                            status: entry.value,
                          ),
                      ],
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.autoReconnectWs,
                  onChanged: settingsCtrl.setAutoReconnectWs,
                  title: const Text(
                    'Tự động kết nối lại WebSocket LAN',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Tự đồng bộ hàng đợi Outbox khi mạng nội bộ ổn định trở lại',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: ValueKey('auto_dl_${settings.autoDownloadMaxMb}'),
                  initialValue:
                      downloadOptions.any(
                        (e) => e.mb == settings.autoDownloadMaxMb,
                      )
                      ? settings.autoDownloadMaxMb
                      : 15,
                  decoration: const InputDecoration(
                    labelText: 'Tự động tải ảnh / tệp nội bộ',
                  ),
                  items: [
                    for (final o in downloadOptions)
                      DropdownMenuItem(value: o.mb, child: Text(o.label)),
                  ],
                  onChanged: (v) {
                    if (v != null) settingsCtrl.setAutoDownloadMaxMb(v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Thông tin kỹ thuật & Chẩn đoán',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DiagnosticRow(
                        label: 'Device ID',
                        value: deviceId,
                        tabular: true,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sao chép Device ID',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: deviceId));
                        showMessage('Đã sao chép Device ID.');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _DiagnosticRow(
                        label: 'Thư mục dữ liệu',
                        value:
                            AppStoragePaths.cachedRootPath ??
                            'Bộ nhớ tạm (Chế độ kiểm thử)',
                        tabular: true,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sao chép thư mục dữ liệu',
                      onPressed: () {
                        final path = AppStoragePaths.cachedRootPath;
                        if (path != null && path.isNotEmpty) {
                          Clipboard.setData(ClipboardData(text: path));
                          showMessage('Đã sao chép đường dẫn thư mục dữ liệu.');
                        }
                      },
                      icon: const Icon(Icons.content_copy_outlined, size: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _DiagnosticRow(label: 'Rust Core', value: rustInfo),
                const SizedBox(height: 8),
                _DiagnosticRow(
                  label: 'Chế độ hoạt động',
                  value: auth.isLiveServerMode
                      ? 'Trực tuyến (Mạng LAN)'
                      : 'Ngoại tuyến (Xem trước)',
                ),
                const SizedBox(height: 8),
                const _DiagnosticRow(
                  label: 'Bảo mật kênh',
                  value: 'TLS 1.3 Nội bộ • AES-256-GCM • Audit Log',
                ),
                const SizedBox(height: 8),
                _DiagnosticRow(
                  label: 'Phiên bản',
                  value:
                      'BVDKKH-Message ${AppBuildInfo.displayVersion} (Air-Gapped LAN)',
                  tabular: true,
                ),
                const SizedBox(height: 8),
                FutureBuilder<ClientLogStats>(
                  future: ClientLogService.instance.getStats(),
                  builder: (ctx, snap) {
                    final stats = snap.data;
                    final label = stats == null
                        ? 'Đang kiểm tra...'
                        : '${stats.fileCount} tệp • ${stats.formattedSize} (${stats.directoryPath})';
                    return _DiagnosticRow(
                      label: 'Nhật ký máy trạm',
                      value: label,
                      tabular: true,
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final now = DateTime.now();
                    final stamp =
                        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
                    final loc = await getSaveLocation(
                      suggestedName: 'bvdkkh-client-diagnostics-$stamp.log',
                    );
                    if (loc == null) return;
                    final saved = await ClientLogService.instance
                        .exportDiagnosticBundle(
                          loc.path,
                          metadata: {
                            'app_version': AppBuildInfo.displayVersion,
                            'server_url': settings.lanServerUrl,
                            'mode': auth.isLiveServerMode ? 'live' : 'preview',
                            'employee_code': auth.user?.employeeCode ?? '-',
                          },
                        );
                    showMessage('Đã xuất nhật ký chẩn đoán: ${saved.path}');
                  },
                  icon: const Icon(Icons.description_outlined, size: 17),
                  label: const Text('Xuất nhật ký chẩn đoán'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final dir = await AppStoragePaths.logsDir();
                    if (Platform.isWindows) {
                      await Process.start('explorer.exe', [dir.path]);
                    } else {
                      await Clipboard.setData(ClipboardData(text: dir.path));
                      showMessage('Đã sao chép đường dẫn thư mục log: ${dir.path}');
                    }
                  },
                  icon: const Icon(Icons.folder_open_outlined, size: 17),
                  label: const Text('Mở thư mục log'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final removed = await ClientLogService.instance.clearLogs();
                    showMessage('Đã dọn $removed tệp nhật ký máy trạm.');
                  },
                  icon: const Icon(Icons.auto_delete_outlined, size: 17),
                  label: const Text('Dọn log cũ'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final removed = await settingsCtrl.clearAllDrafts();
                    showMessage('Đã xóa $removed bản nháp tin nhắn.');
                  },
                  icon: const Icon(Icons.cleaning_services_outlined, size: 17),
                  label: const Text('Xóa toàn bộ bản nháp'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final removed = await ref
                        .read(mediaCacheProvider.notifier)
                        .clearDiskCache();
                    showMessage(
                      'Đã xóa $removed tệp cache ảnh/tệp/ghi âm.',
                    );
                  },
                  icon: const Icon(Icons.delete_sweep_outlined, size: 17),
                  label: const Text('Xóa cache tệp & ghi âm'),
                ),
                OutlinedButton.icon(
                  onPressed: (auth.isLiveServerMode &&
                          auth.accessToken != null &&
                          !isResyncing.value)
                      ? () async {
                          isResyncing.value = true;
                          try {
                            await ref
                                .read(chatRepositoryProvider)
                                .syncAllFromServer(
                                  api: ref.read(hospitalApiClientProvider),
                                  baseUrl: settings.lanServerUrl,
                                  accessToken: auth.accessToken!,
                                  currentUserId: auth.user?.id,
                                );
                            showMessage('Đã đồng bộ lại dữ liệu từ máy chủ LAN.');
                          } catch (err) {
                            showMessage('Không thể đồng bộ: $err');
                          } finally {
                            if (context.mounted) {
                              isResyncing.value = false;
                            }
                          }
                        }
                      : null,
                  icon: isResyncing.value
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded, size: 17),
                  label: const Text('Đồng bộ lại từ máy chủ'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await settingsCtrl.resetDefaults();
                    showMessage(
                      'Đã khôi phục cài đặt mặc định (giữ nguyên địa chỉ máy chủ LAN).',
                    );
                  },
                  icon: const Icon(Icons.restore_rounded, size: 17),
                  label: const Text('Khôi phục cài đặt mặc định'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    Widget buildSystemAndUpdateSection() {
      final update = ref.watch(updaterControllerProvider);
      final updaterCtrl = ref.read(updaterControllerProvider.notifier);
      final desktopSystem = ref.read(desktopSystemServiceProvider);
      final release = update.availableRelease;

      Future<void> triggerInstall() async {
        final callState = ref.read(callControllerProvider);
        if (callState is! CallIdle) {
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Đang có cuộc gọi nội bộ'),
              content: Text(
                'Cài đặt phiên bản v${release?.version ?? ""} sẽ khởi động lại ứng dụng và kết thúc cuộc gọi hiện tại. Bạn có muốn tiếp tục?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Để sau'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.crimsonUrgent,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Cài đặt & khởi động lại'),
                ),
              ],
            ),
          );
          if (ok != true || !context.mounted) return;
        }
        final err = await updaterCtrl.installDownloadedUpdate();
        if (err != null) {
          showMessage(err);
        }
      }

      String formatBytes(int bytes) {
        if (bytes <= 0) return '0 B';
        if (bytes < 1024 * 1024) {
          return '${(bytes / 1024).toStringAsFixed(0)} KB';
        }
        return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
      }

      String formatCheckedTime(DateTime? dt) {
        if (dt == null) return 'Chưa kiểm tra trong phiên này';
        final local = dt.toLocal();
        final hh = local.hour.toString().padLeft(2, '0');
        final mm = local.minute.toString().padLeft(2, '0');
        final dd = local.day.toString().padLeft(2, '0');
        final mo = local.month.toString().padLeft(2, '0');
        return 'Lần kiểm tra gần nhất: $hh:$mm $dd/$mo/${local.year}';
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(
            title: 'Hệ thống & Cập nhật',
            subtitle:
                'Quản lý chạy nền ở khay hệ thống, khởi động cùng Windows và tự động cập nhật phiên bản mới',
          ),
          _SettingsCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    'Khởi động & Chạy nền Windows',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: inkPrimary,
                    ),
                  ),
                ),
                SwitchListTile(
                  key: const Key('run_in_background_switch'),
                  value: settings.runInBackground,
                  onChanged: settingsCtrl.setRunInBackground,
                  title: const Text(
                    'Chạy nền (thu gọn xuống khay hệ thống)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    settings.runInBackground
                        ? 'Đang bật: bấm nút X sẽ ẩn cửa sổ xuống khay hệ thống để tiếp tục nhận tin nhắn và cuộc gọi'
                        : 'Đang tắt: bấm nút X sẽ thoát hoàn toàn ứng dụng',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  key: const Key('launch_at_startup_switch'),
                  value: settings.launchAtStartup,
                  onChanged: settingsCtrl.setLaunchAtStartup,
                  title: const Text(
                    'Khởi động cùng Windows',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    settings.launchAtStartup
                        ? (settings.runInBackground
                              ? 'Đang bật: tự mở ẩn dưới khay hệ thống khi đăng nhập Windows'
                              : 'Đang bật: tự mở cửa sổ chính khi đăng nhập Windows')
                        : 'Đang tắt: chỉ chạy khi người dùng mở thủ công',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: desktopSystem.hideToTray,
                        icon: const Icon(
                          Icons.vertical_align_bottom_outlined,
                          size: 16,
                        ),
                        label: const Text('Thu gọn xuống khay hệ thống'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.crimsonInk,
                          side: BorderSide(color: p.crimsonBorder),
                        ),
                        onPressed: desktopSystem.quitApplication,
                        icon: const Icon(Icons.power_settings_new, size: 16),
                        label: const Text('Thoát hoàn toàn'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cập nhật phiên bản',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            formatCheckedTime(update.lastCheckedAt),
                            style: TextStyle(fontSize: 12, color: inkMuted),
                          ),
                        ],
                      ),
                    ),
                    HospitalMetaTag(
                      label:
                          '${AppBuildInfo.displayVersion} (Build ${AppBuildInfo.buildNumber})',
                      tabular: true,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(),
                SwitchListTile(
                  key: const Key('auto_check_updates_switch'),
                  contentPadding: EdgeInsets.zero,
                  value: settings.autoCheckUpdates,
                  onChanged: settingsCtrl.setAutoCheckUpdates,
                  title: const Text(
                    'Tự động kiểm tra và tải ngầm bản cập nhật mới',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    'Tải ngầm, xác minh SHA-256 và thông báo để bạn bấm "Cài đặt & khởi động lại"',
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Nguồn cập nhật',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<UpdateSource>(
                  segments: const [
                    ButtonSegment(
                      value: UpdateSource.auto,
                      label: Text('Tự động'),
                    ),
                    ButtonSegment(
                      value: UpdateSource.lan,
                      label: Text('Máy chủ LAN'),
                    ),
                    ButtonSegment(
                      value: UpdateSource.github,
                      label: Text('GitHub Releases'),
                    ),
                  ],
                  selected: {settings.updateSource},
                  onSelectionChanged: (sel) =>
                      settingsCtrl.setUpdateSource(sel.first),
                ),
                if (settings.updateSource != UpdateSource.lan) ...[
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('github_update_repo_field'),
                          controller: githubRepoController,
                          decoration: const InputDecoration(
                            labelText: 'Kho GitHub Releases (owner/repo)',
                            hintText: 'vd: bvdkkh/bvdkkh-message',
                            prefixIcon: Icon(Icons.code_outlined, size: 18),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await settingsCtrl.setGithubUpdateRepo(
                              githubRepoController.text,
                            );
                            showMessage('Đã lưu kho cập nhật GitHub.');
                          },
                          icon: const Icon(Icons.save_outlined, size: 16),
                          label: const Text('Lưu'),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                if (update.stage == UpdateStage.checking) ...[
                  Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Đang kiểm tra phiên bản mới...',
                        style: TextStyle(fontSize: 13, color: inkSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ] else if (update.stage == UpdateStage.downloading ||
                    update.stage == UpdateStage.verifying) ...[
                  Text(
                    update.stage == UpdateStage.verifying
                        ? 'Đang xác minh chữ ký băm SHA-256...'
                        : 'Đang tải v${release?.version ?? ""} (${formatBytes(update.receivedBytes)} / ${formatBytes(update.totalBytes)})',
                    style: AppTheme.tabular(
                      TextStyle(fontSize: 13, color: inkPrimary),
                    ),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: update.downloadProgress > 0
                        ? update.downloadProgress
                        : null,
                  ),
                  const SizedBox(height: 12),
                ] else if (update.stage == UpdateStage.readyToInstall &&
                    release != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.leafGreenSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.leafGreenBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.verified_outlined,
                              size: 18,
                              color: p.leafGreenInk,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Đã sẵn sàng phiên bản v${release.version} (đã xác minh SHA-256)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: p.leafGreenInk,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const Key('settings_install_update_button'),
                          onPressed: triggerInstall,
                          icon: const Icon(Icons.restart_alt_rounded, size: 16),
                          label: const Text('Cài đặt & khởi động lại'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else if (update.stage == UpdateStage.upToDate) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p.leafGreenSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.leafGreenBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 16,
                          color: p.leafGreenInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Bạn đang sử dụng phiên bản mới nhất (${AppBuildInfo.displayVersion}).',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.leafGreenInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else if (update.stage == UpdateStage.error &&
                    update.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p.crimsonSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.crimsonBorder),
                    ),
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
                            update.errorMessage!,
                            style: TextStyle(
                              fontSize: 12,
                              color: p.crimsonInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton.icon(
                  key: const Key('check_updates_now_button'),
                  onPressed: update.isBusy
                      ? null
                      : () => updaterCtrl.checkForUpdates(manual: true),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Kiểm tra cập nhật ngay'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final activePanel = switch (sectionIndex.value) {
      1 => buildAppearanceSection(),
      2 => buildNotificationsSection(),
      3 => buildCallsSection(),
      4 => buildSecuritySection(),
      5 => buildNetworkSection(),
      6 => buildSystemAndUpdateSection(),
      _ => buildProfileSection(),
    };

    return ColoredBox(
      color: canvasColor,
      child: Row(
        children: [
          // Left settings category rail (248px)
          SizedBox(
            width: 248,
            child: Material(
              color: surfaceColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cài đặt',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tùy chỉnh máy trạm bệnh viện',
                          style: TextStyle(fontSize: 12, color: inkMuted),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _categories.length,
                      itemBuilder: (_, index) {
                        final item = _categories[index];
                        final selected = sectionIndex.value == index;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Material(
                            color: selected
                                ? p.primarySoft
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => sectionIndex.value = index,
                              child: Container(
                                height: 36,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      item.icon,
                                      size: 18,
                                      color: selected
                                          ? primaryColor
                                          : inkSecondary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: selected
                                              ? primaryColor
                                              : inkPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const HospitalAppLogo(size: 24, radius: 6),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'BVDKKH-Message ${AppBuildInfo.displayVersion}',
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.tabular(
                              TextStyle(fontSize: 12, color: inkMuted),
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
          // Right scrollable panel
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: activePanel,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: p.inkPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 13,
              color: p.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _PinSetupDialog extends StatefulWidget {
  const _PinSetupDialog({required this.isUpdate});

  final bool isUpdate;

  @override
  State<_PinSetupDialog> createState() => _PinSetupDialogState();
}

class _PinSetupDialogState extends State<_PinSetupDialog> {
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _pinController.text.trim();
    final confirm = _confirmController.text.trim();
    if (pin.length < 4 || pin.length > 6) {
      setState(() => _errorText = 'Mã PIN phải có từ 4 đến 6 chữ số.');
      return;
    }
    if (pin != confirm) {
      setState(() => _errorText = 'Hai lần nhập mã PIN chưa trùng khớp.');
      return;
    }
    Navigator.of(context).pop(pin);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return AlertDialog(
      title: Text(
        widget.isUpdate
            ? 'Đổi mã PIN khóa nhanh'
            : 'Thiết lập mã PIN khóa nhanh',
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mã PIN cục bộ gồm 4 đến 6 chữ số để mở khóa màn hình khi rời máy trạm',
                style: TextStyle(fontSize: 12, color: p.inkSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('pin_input_field'),
                controller: _pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Mã PIN mới (4-6 số)',
                  counterText: '',
                  prefixIcon: Icon(Icons.pin_outlined, size: 18),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('pin_confirm_field'),
                controller: _confirmController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Nhập lại mã PIN',
                  counterText: '',
                  prefixIcon: Icon(Icons.check_circle_outline, size: 18),
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: TextStyle(
                    fontSize: 12,
                    color: p.crimsonInk,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Lưu mã PIN'),
        ),
      ],
    );
  }
}

class _DiagnosticRow extends StatelessWidget {
  const _DiagnosticRow({
    required this.label,
    required this.value,
    this.tabular = false,
  });

  final String label;
  final String value;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final valueStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: p.inkPrimary,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 172,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: p.inkMuted,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: tabular ? AppTheme.tabular(valueStyle) : valueStyle,
          ),
        ),
      ],
    );
  }
}

class _InfraComponentBadge extends StatelessWidget {
  const _InfraComponentBadge({required this.name, required this.status});

  final String name;
  final String status;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = switch (name) {
      'database' => 'PostgreSQL',
      'valkey' => 'Valkey (Redis)',
      'minio' => 'MinIO',
      'clamav' => 'ClamAV',
      'livekit' => 'LiveKit',
      'coturn' => 'coturn TURN',
      _ => name,
    };
    final isOk = status == 'ok' || status == 'configured' || status == 'memory';
    final isErr = status == 'error';
    final dotColor = isOk
        ? p.leafGreenDot
        : (isErr ? p.crimsonDot : p.amberDot);

    return HospitalMetaTag(
      label: '$label: $status',
      dotColor: dotColor,
      tabular: true,
    );
  }
}
