import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chats/presentation/chat_detail_screen.dart';
import '../../chats/presentation/new_group_screen.dart';
import '../../messaging/presentation/messaging_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../setup/data/setup_controller.dart';
import '../../setup/presentation/welcome_screen.dart';

/// Bridges a Riverpod provider to [GoRouter]'s `refreshListenable` so the router
/// re-evaluates its redirect whenever the setup state changes.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(setupProvider, (_, __) => notifyListeners());
  }
}

/// Single-flag routing: no account system, so the whole redirect is just
/// "has the user finished setup?". false → Welcome, true → Messaging.
/// (More routes — /chat/:id, /settings, /new — are added as those screens land.)
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);

  return GoRouter(
    initialLocation: '/messaging',
    refreshListenable: refresh,
    redirect: (context, state) {
      final done = ref.read(setupProvider).hasCompletedSetup;
      final loc = state.matchedLocation;

      if (!done) return loc == '/welcome' ? null : '/welcome';
      if (loc == '/welcome') return '/messaging';
      return null;
    },
    routes: [
      GoRoute(path: '/welcome', builder: (c, s) => const WelcomeScreen()),
      GoRoute(path: '/messaging', builder: (c, s) => const MessagingScreen()),
      GoRoute(
        path: '/chat/:id',
        builder: (c, s) => ChatDetailScreen(chatId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/new-group', builder: (c, s) => const NewGroupScreen()),
      GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
    ],
  );
});
