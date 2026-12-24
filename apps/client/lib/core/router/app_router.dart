import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/providers/auth_providers.dart';
import '../../features/chat/presentation/chat_shell_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final isAuthenticated = ref.watch(
    authControllerProvider.select((s) => s.isAuthenticated),
  );

  return GoRouter(
    initialLocation: isAuthenticated ? '/workspace' : '/login',
    redirect: (context, state) {
      final isLogin = state.matchedLocation == '/login';
      if (!isAuthenticated && !isLogin) {
        return '/login';
      }
      if (isAuthenticated && isLogin) {
        return '/workspace';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/workspace', builder: (_, _) => const ChatShellScreen()),
    ],
  );
});
