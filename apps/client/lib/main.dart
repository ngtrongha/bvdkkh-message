import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/services/desktop_notification_service.dart';
import 'core/services/desktop_system_service.dart';
import 'core/theme/app_theme.dart';
import 'features/bootstrap/presentation/splash_loading_screen.dart';
import 'features/settings/providers/settings_providers.dart';
import 'features/updater/providers/updater_providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HospitalBootstrapApp());
}

class HospitalChatApp extends HookConsumerWidget {
  const HospitalChatApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(
      settingsControllerProvider.select((s) => s.themeMode),
    );

    useEffect(() {
      final settings = ref.read(settingsControllerProvider);
      final desktopSystem = ref.read(desktopSystemServiceProvider);
      final updater = ref.read(updaterControllerProvider.notifier);
      final notifications = ref.read(desktopNotificationServiceProvider);

      desktopSystem.syncStartupAndBackground(
        runInBackground: settings.runInBackground,
        launchAtStartup: settings.launchAtStartup,
      );
      desktopSystem.setOnTrayCheckUpdate(() {
        updater.checkForUpdates(manual: true);
      });
      notifications.onNotificationTapped = (_) {
        desktopSystem.showWindow();
      };
      updater.startBackgroundSchedule();

      return () {
        desktopSystem.setOnTrayCheckUpdate(null);
      };
    }, const []);

    return MaterialApp.router(
      title: 'BVDKKH-Message',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
