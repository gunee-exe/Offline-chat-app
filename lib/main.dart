import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'chats/data/local_chat_repository.dart';
import 'core/local/prefs.dart';
import 'core/notifications/message_notifier.dart';
import 'core/notifications/notification_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'discovery/discovery_providers.dart';

Future<void> main() async {
  // Load prefs before the app starts so the provider graph can read them
  // synchronously (setup flag, username, theme).
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const LanChatApp(),
    ),
  );
}

class LanChatApp extends ConsumerStatefulWidget {
  const LanChatApp({super.key});

  @override
  ConsumerState<LanChatApp> createState() => _LanChatAppState();
}

class _LanChatAppState extends ConsumerState<LanChatApp> {
  @override
  void initState() {
    super.initState();
    final notifications = ref.read(notificationServiceProvider);
    // Tapping a notification opens that chat.
    notifications.onOpenChat = (chatId) {
      ref.read(routerProvider).push('/chat/$chatId');
    };
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await notifications.init();
      await notifications.requestPermissions();
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeControllerProvider);

    // Keep the LAN stack (transport server + mDNS) alive for the whole app so
    // messages arrive on any screen, not just the Online-now tab.
    ref.watch(networkStartProvider);
    // Instantiate the chat repository at the root so its inbound-message
    // subscription is live from app start (ingest even before opening a chat).
    ref.watch(chatRepositoryProvider);
    // Keep the notifier alive so incoming messages raise notifications.
    ref.watch(messageNotifierProvider);

    return MaterialApp.router(
      title: 'Offline Chat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
