import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hospital_brand_widgets.dart';
import '../../chat/providers/chat_providers.dart';
import '../providers/auth_providers.dart';

class LoginScreen extends HookConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final activeServerUrl = useState(prefs.lanServerUrl);
    final keepSignedIn = useState(prefs.keepSignedIn);
    final rememberCredentials = useState(prefs.rememberCredentials);
    final hasSavedCreds = useState(prefs.hasSavedCredentials);

    final isActivationMode = useState(false);
    final obscurePassword = useState(true);
    final employeeCodeController = useTextEditingController(
      text: prefs.rememberCredentials ? prefs.savedEmployeeCode : '',
    );
    final passwordController = useTextEditingController(
      text: prefs.rememberCredentials ? prefs.savedPassword : '',
    );
    final activationCodeController = useTextEditingController();

    Future<void> handleSubmit() async {
      final notifier = ref.read(authControllerProvider.notifier);
      final ok = isActivationMode.value
          ? await notifier.activateProvisionedAccount(
              employeeCode: employeeCodeController.text,
              activationCode: activationCodeController.text,
              newPassword: passwordController.text,
              keepSignedIn: keepSignedIn.value,
              rememberCredentials: rememberCredentials.value,
            )
          : await notifier.signInWithEmployeeCode(
              employeeCode: employeeCodeController.text,
              password: passwordController.text,
              keepSignedIn: keepSignedIn.value,
              rememberCredentials: rememberCredentials.value,
            );
      if (ok && !ref.read(authControllerProvider).isLiveServerMode) {
        await ref.read(chatRepositoryProvider).seedDemoHospitalDataIfEmpty();
      }
    }

    final p = context.palette;

    Future<void> showServerConfigDialog() async {
      final urlController = TextEditingController(text: prefs.lanServerUrl);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cấu hình máy chủ nội bộ (LAN)'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hệ thống vận hành trong mạng cách ly 100%. Nhập địa chỉ máy chủ do Phòng CNTT cấp.',
                  style: TextStyle(fontSize: 13, color: p.inkSecondary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: urlController,
                  decoration: const InputDecoration(
                    labelText: 'Địa chỉ máy chủ',
                    hintText: 'https://chat.bvdkkh.local',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () async {
                await prefs.setLanServerUrl(urlController.text);
                activeServerUrl.value = prefs.lanServerUrl;
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Lưu cấu hình'),
            ),
          ],
        ),
      );
      urlController.dispose();
    }

    return Scaffold(
      backgroundColor: p.surface,
      body: Row(
        children: [
          // Left institutional brand panel (Deep Navy #0E2346)
          Expanded(
            flex: 5,
            child: Container(
              color: AppTheme.railNavy,
              padding: const EdgeInsets.all(48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      HospitalAppLogo(size: 40, radius: 10),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BVDKKH-Message',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Bệnh viện Đa khoa Khánh Hòa',
                              style: TextStyle(
                                color: AppTheme.onRailMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const HospitalOfficialSeal(size: 88),
                      const SizedBox(height: 24),
                      const Text(
                        'Trao đổi & Hội chẩn\nNội bộ An toàn',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const HospitalTricolorBar(width: 96, height: 3),
                      const SizedBox(height: 16),
                      const Text(
                        'Vận hành hoàn toàn trong mạng LAN bệnh viện. '
                        'Tài khoản nhân viên được cấp phát tập trung bởi Phòng CNTT.',
                        style: TextStyle(
                          color: AppTheme.onRail,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lan_outlined,
                              size: 16,
                              color: AppTheme.leafGreen,
                            ),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Mạng cách ly 100% — Không truyền dữ liệu ra ngoài',
                                style: TextStyle(
                                  color: AppTheme.onRail,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: AppTheme.leafGreen,
                        size: 16,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Bảo mật Mức 1 • TLS 1.3 Nội bộ • AES-256-GCM • Audit Log',
                          style: TextStyle(
                            color: AppTheme.onRailMuted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Right login / activation card
          Expanded(
            flex: 6,
            child: ColoredBox(
              color: p.canvas,
              child: Center(
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Container(
                      margin: const EdgeInsets.all(32),
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isActivationMode.value
                              ? 'Kích hoạt tài khoản mới'
                              : 'Đăng nhập nhân viên',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.3,
                            color: p.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isActivationMode.value
                              ? 'Nhập mã kích hoạt dùng một lần do Phòng CNTT cấp'
                              : 'Sử dụng mã nhân viên và mật khẩu nội bộ bệnh viện',
                          style: TextStyle(
                            fontSize: 13,
                            color: p.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 24),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                              value: false,
                              label: Text('Đăng nhập'),
                            ),
                            ButtonSegment(
                              value: true,
                              label: Text('Kích hoạt lần đầu'),
                            ),
                          ],
                          selected: {isActivationMode.value},
                          onSelectionChanged: (sel) {
                            isActivationMode.value = sel.first;
                          },
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          key: const Key('employee_code_field'),
                          controller: employeeCodeController,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Mã nhân viên',
                            hintText: 'VD: ADMIN001 hoặc BS0012',
                            prefixIcon: Icon(Icons.badge_outlined, size: 18),
                          ),
                        ),
                        if (isActivationMode.value) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: activationCodeController,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Mã kích hoạt (1 lần)',
                              prefixIcon: Icon(Icons.key_outlined, size: 18),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('password_field'),
                          controller: passwordController,
                          obscureText: obscurePassword.value,
                          onSubmitted: (_) => handleSubmit(),
                          decoration: InputDecoration(
                            labelText: isActivationMode.value
                                ? 'Mật khẩu mới (≥ 8 ký tự)'
                                : 'Mật khẩu',
                            prefixIcon: const Icon(
                              Icons.lock_outline,
                              size: 18,
                            ),
                            suffixIcon: IconButton(
                              onPressed: () {
                                obscurePassword.value = !obscurePassword.value;
                              },
                              icon: Icon(
                                obscurePassword.value
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () {
                                keepSignedIn.value = !keepSignedIn.value;
                              },
                              child: Row(
                                children: [
                                  Checkbox(
                                    key: const Key('keep_signed_in_checkbox'),
                                    value: keepSignedIn.value,
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    onChanged: (v) {
                                      keepSignedIn.value = v ?? false;
                                    },
                                  ),
                                  Expanded(
                                    child: Text(
                                      'Duy trì phiên đăng nhập',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.inkSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () async {
                                final next = !rememberCredentials.value;
                                rememberCredentials.value = next;
                                if (!next && hasSavedCreds.value) {
                                  await prefs.clearSavedCredentials();
                                  hasSavedCreds.value = false;
                                }
                              },
                              child: Row(
                                children: [
                                  Checkbox(
                                    key: const Key(
                                      'remember_credentials_checkbox',
                                    ),
                                    value: rememberCredentials.value,
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    onChanged: (v) async {
                                      final next = v ?? false;
                                      rememberCredentials.value = next;
                                      if (!next && hasSavedCreds.value) {
                                        await prefs.clearSavedCredentials();
                                        hasSavedCreds.value = false;
                                      }
                                    },
                                  ),
                                  Expanded(
                                    child: Text(
                                      'Lưu tài khoản & mật khẩu',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.inkSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (hasSavedCreds.value) ...[
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              key: const Key('clear_saved_credentials_btn'),
                              onPressed: () async {
                                await prefs.clearSavedCredentials();
                                employeeCodeController.clear();
                                passwordController.clear();
                                rememberCredentials.value = false;
                                hasSavedCreds.value = false;
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                visualDensity: VisualDensity.compact,
                                foregroundColor: p.inkMuted,
                              ),
                              icon: const Icon(Icons.delete_outline, size: 15),
                              label: const Text(
                                'Xóa thông tin đã lưu',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                        if (auth.errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: p.crimsonSoft,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: p.crimsonBorder),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 16,
                                  color: p.crimsonInk,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    auth.errorMessage!,
                                    style: TextStyle(
                                      color: p.crimsonInk,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: auth.isSubmitting ? null : handleSubmit,
                          child: auth.isSubmitting
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: p.onPrimary,
                                  ),
                                )
                              : Text(
                                  isActivationMode.value
                                      ? 'Kích hoạt & Đăng nhập'
                                      : 'Đăng nhập',
                                ),
                        ),
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 180),
                              child: Text(
                                activeServerUrl.value,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.tabular(
                                  TextStyle(
                                    fontSize: 12,
                                    color: p.inkMuted,
                                  ),
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: showServerConfigDialog,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 8,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(Icons.dns_outlined, size: 16),
                              label: const Text('Cấu hình máy chủ LAN'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
