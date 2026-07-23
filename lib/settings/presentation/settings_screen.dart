import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chats/data/local_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/frosted_card.dart';
import '../../core/widgets/gradient_background.dart';
import '../../core/widgets/user_avatar.dart';
import '../../setup/data/setup_controller.dart';
import '../../setup/data/username.dart';

/// Trimmed settings: theme, change username, clear local data, and an honest
/// about note. No account/sign-out/email — none of that applies here.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final username = ref.watch(currentUsernameProvider) ?? '';
    final themeMode = ref.watch(themeControllerProvider);

    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('settings')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FrostedCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  UserAvatar(name: username, seed: username, size: 52),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(username,
                          style: Theme.of(context).textTheme.titleMedium),
                      Text('@$username',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionLabel('appearance'),
            FrostedCard(
              child: Column(
                children: [
                  for (final mode in ThemeMode.values)
                    RadioListTile<ThemeMode>(
                      value: mode,
                      groupValue: themeMode,
                      onChanged: (m) {
                        if (m != null) {
                          ref.read(themeControllerProvider.notifier).set(m);
                        }
                      },
                      title: Text(_themeLabel(mode)),
                      activeColor: AppColors.accent,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionLabel('profile'),
            FrostedCard(
              child: ListTile(
                leading: const Icon(Icons.edit_rounded),
                title: const Text('change username'),
                subtitle: const Text('local only — instant'),
                onTap: () => _editUsername(context, ref),
              ),
            ),
            const SizedBox(height: 16),
            _SectionLabel('data'),
            FrostedCard(
              child: ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Color(0xFFEF4444)),
                title: const Text('clear all local data'),
                subtitle: const Text('wipes chat history and resets setup'),
                onTap: () => _confirmClear(context, ref),
              ),
            ),
            const SizedBox(height: 16),
            _SectionLabel('about'),
            const FrostedCard(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AboutLine(
                    icon: Icons.sync_disabled_rounded,
                    text: 'no sync: if you were offline when a message was '
                        'sent, you never receive it.',
                  ),
                  SizedBox(height: 12),
                  _AboutLine(
                    icon: Icons.lock_open_rounded,
                    text: 'traffic on the WiFi is not encrypted in this '
                        'version — use it on networks you trust.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Center(
              child: Text('offline chat · v1.0.0',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }

  String _themeLabel(ThemeMode m) => switch (m) {
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
      };

  Future<void> _editUsername(BuildContext context, WidgetRef ref) async {
    final controller =
        TextEditingController(text: ref.read(currentUsernameProvider) ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        String? error;
        return StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: const Text('change username'),
            content: TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                prefixText: '@',
                errorText: error,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('cancel'),
              ),
              TextButton(
                onPressed: () {
                  final name = controller.text.trim().toLowerCase();
                  final err = validateUsername(name);
                  if (err != null) {
                    setState(() => error = err);
                    return;
                  }
                  Navigator.pop(dialogContext, name);
                },
                child: const Text('save'),
              ),
            ],
          ),
        );
      },
    );

    if (result != null) {
      await ref.read(setupProvider.notifier).changeUsername(result);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'saved — restart the app so others see your new name'),
          ),
        );
      }
    }
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('clear all local data?'),
        content: const Text(
            'this deletes all chat history and returns you to setup. it '
            'cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('clear',
                style: TextStyle(color: Color(0xFFEF4444))),
          ),
        ],
      ),
    );

    if (ok == true) {
      await LocalStore().clear();
      await ref.read(setupProvider.notifier).clearAll();
      // Router redirect (watching setupProvider) sends us back to Welcome.
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 8),
      child: Text(text.toUpperCase(),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                letterSpacing: 1.1,
                color: Theme.of(context).textTheme.bodySmall?.color,
              )),
    );
  }
}

class _AboutLine extends StatelessWidget {
  const _AboutLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).textTheme.bodySmall?.color;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: secondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: secondary)),
        ),
      ],
    );
  }
}
