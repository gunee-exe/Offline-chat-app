import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chats/data/local_chat_repository.dart';
import '../../chats/presentation/widgets/chat_tile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/gradient_background.dart';
import '../../core/widgets/user_avatar.dart';
import '../../discovery/discovery_providers.dart';
import '../../discovery/online_peer.dart';
import '../../setup/data/setup_controller.dart';

/// Main/home screen with two tabs: "Online now" (live mDNS peer list) and
/// "Chats" (existing conversations).
class MessagingScreen extends ConsumerStatefulWidget {
  const MessagingScreen({super.key});

  @override
  ConsumerState<MessagingScreen> createState() => _MessagingScreenState();
}

class _MessagingScreenState extends ConsumerState<MessagingScreen> {
  int _tab = 0; // 0 = online now, 1 = chats

  @override
  Widget build(BuildContext context) {
    final username = ref.watch(currentUsernameProvider) ?? '';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              _Header(username: username),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    _Segment(
                      label: 'online now',
                      active: _tab == 0,
                      onTap: () => setState(() => _tab = 0),
                    ),
                    const SizedBox(width: 8),
                    _Segment(
                      label: 'chats',
                      active: _tab == 1,
                      onTap: () => setState(() => _tab = 1),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _tab == 0 ? const _OnlineNowTab() : const _ChatsTab(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Open (or reuse) the 1:1 chat with [peer] and navigate into it.
Future<void> _openChatWith(
    BuildContext context, WidgetRef ref, OnlinePeer peer) async {
  final repo = ref.read(chatRepositoryProvider);
  if (repo == null) return;
  final id = await repo.startDirectChat(peer.asAppUser());
  if (context.mounted) context.push('/chat/$id');
}

class _Header extends StatelessWidget {
  const _Header({required this.username});
  final String username;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('offline chat',
                    style: Theme.of(context).textTheme.headlineSmall),
                Text('@$username',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.group_add_rounded),
            tooltip: 'new group',
            onPressed: () => context.push('/new-group'),
          ),
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            tooltip: 'settings',
            onPressed: () => context.push('/settings'),
          ),
          const SizedBox(width: 4),
          UserAvatar(name: username, seed: username, size: 40),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      onTap: onTap,
      tint: active ? AppColors.accent : null,
      borderRadius: 20,
      blur: 16,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: active
              ? (Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : AppColors.accent)
              : Theme.of(context).textTheme.bodyMedium?.color,
        ),
      ),
    );
  }
}

class _OnlineNowTab extends ConsumerWidget {
  const _OnlineNowTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final peersAsync = ref.watch(onlinePeersProvider);

    return peersAsync.when(
      loading: () => const _Hint(
          icon: Icons.wifi_find, text: 'looking for people on your WiFi…'),
      error: (e, _) =>
          _Hint(icon: Icons.error_outline, text: 'discovery error: $e'),
      data: (peers) {
        if (peers.isEmpty) {
          return const _Hint(
            icon: Icons.wifi_find,
            text: 'no one online yet.\nopen the app on another device on the same WiFi.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: peers.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) => _PeerTile(peer: peers[i]),
        );
      },
    );
  }
}

class _PeerTile extends ConsumerWidget {
  const _PeerTile({required this.peer});
  final OnlinePeer peer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GlassSurface(
      borderRadius: 18,
      padding: const EdgeInsets.all(12),
      onTap: () => _openChatWith(context, ref, peer),
      child: Row(
        children: [
          UserAvatar(name: peer.username, seed: peer.username, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('@${peer.username}',
                    style: Theme.of(context).textTheme.titleMedium),
                Text('${peer.host}:${peer.port}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: Color(0xFF22C55E),
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatsTab extends ConsumerWidget {
  const _ChatsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatsAsync = ref.watch(chatsStreamProvider);

    return chatsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _Hint(icon: Icons.error_outline, text: 'error: $e'),
      data: (chats) {
        if (chats.isEmpty) {
          return const _Hint(
            icon: Icons.forum_outlined,
            text: 'no conversations yet.\ntap someone in "online now" to start.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: chats.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final chat = chats[i];
            return ChatTile(
              chat: chat,
              onTap: () {
                ref.read(chatRepositoryProvider)?.markRead(chat.id);
                context.push('/chat/${chat.id}');
              },
            );
          },
        );
      },
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 40, color: Theme.of(context).textTheme.bodySmall?.color),
            const SizedBox(height: 14),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
