import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/gradient_background.dart';
import '../../core/widgets/user_avatar.dart';
import '../../discovery/discovery_providers.dart';
import '../data/local_chat_repository.dart';

/// Create a group from the people currently online. A group is just a local
/// member list — there's no host — so you can only add reachable peers (they
/// need to receive the invite). Sending later fans out to every online member.
class NewGroupScreen extends ConsumerStatefulWidget {
  const NewGroupScreen({super.key});

  @override
  ConsumerState<NewGroupScreen> createState() => _NewGroupScreenState();
}

class _NewGroupScreenState extends ConsumerState<NewGroupScreen> {
  final _titleController = TextEditingController();
  final _selected = <String>{};
  bool _creating = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_selected.isEmpty) return;
    setState(() => _creating = true);
    final repo = ref.read(chatRepositoryProvider);
    if (repo == null) return;
    final id = await repo.createGroup(
      title: _titleController.text,
      memberIds: _selected.toList(),
    );
    if (mounted) context.pushReplacement('/chat/$id');
  }

  @override
  Widget build(BuildContext context) {
    final peersAsync = ref.watch(onlinePeersProvider);

    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => context.pop(),
          ),
          title: const Text('new group'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    labelText: 'group name',
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                  child: Text('add people who are online',
                      style: Theme.of(context).textTheme.bodySmall),
                ),
              ),
              Expanded(
                child: peersAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('error: $e')),
                  data: (peers) {
                    if (peers.isEmpty) {
                      return Center(
                        child: Text('no one online to add',
                            style: Theme.of(context).textTheme.bodyMedium),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: peers.length,
                      itemBuilder: (_, i) {
                        final peer = peers[i];
                        final checked = _selected.contains(peer.username);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: GlassSurface(
                            borderRadius: 16,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            onTap: () => setState(() {
                              checked
                                  ? _selected.remove(peer.username)
                                  : _selected.add(peer.username);
                            }),
                            child: Row(
                              children: [
                                UserAvatar(
                                    name: peer.username,
                                    seed: peer.username,
                                    size: 40),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text('@${peer.username}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                ),
                                Icon(
                                  checked
                                      ? Icons.check_circle_rounded
                                      : Icons.circle_outlined,
                                  color: checked
                                      ? AppColors.accent
                                      : Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.color,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: GlassButton(
                    onPressed:
                        (_selected.isEmpty || _creating) ? null : _create,
                    tint: AppColors.accent,
                    child: _creating
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text('create group (${_selected.length})'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
