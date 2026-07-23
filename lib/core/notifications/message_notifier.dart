import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chats/data/local_chat_repository.dart';
import '../../chats/data/local_profile.dart';
import '../../chats/domain/chat.dart';
import '../../chats/domain/message.dart';
import 'notification_service.dart';

/// A chatId from a tapped notification, queued until the app can open it.
final pendingChatIdProvider = StateProvider<String?>((ref) => null);

/// Watches the aggregate "all my chats" stream (the same one that powers unread
/// badges) and fires a local notification for each genuinely new message —
/// skipping ones I sent, muted chats, and the chat I'm currently viewing.
/// Deduped on message id against redelivered snapshots. Kept alive by being
/// watched at the app root.
///
/// This is Textify's notifier verbatim except for two seams: the data source is
/// our local [chatsStreamProvider], and names resolve directly from usernames
/// (no profile lookup).
final messageNotifierProvider = Provider<void>((ref) {
  final currentUid = ref.watch(currentUidProvider);
  if (currentUid == null) return; // only after setup

  final service = ref.watch(notificationServiceProvider);

  final seen = <String>{};
  var seeded = false;

  ref.listen<AsyncValue<List<Chat>>>(chatsStreamProvider, (_, next) {
    final chats = next.valueOrNull;
    if (chats == null) return;

    // The first real snapshot is history — record ids, don't notify.
    if (!seeded) {
      for (final c in chats) {
        final id = c.lastMessage?.id;
        if (id != null && id.isNotEmpty) seen.add(id);
      }
      seeded = true;
      return;
    }

    for (final chat in chats) {
      final last = chat.lastMessage;
      if (last == null || last.id.isEmpty) continue;
      if (seen.contains(last.id)) continue; // dedupe redelivery
      seen.add(last.id);

      if (last.senderId == currentUid) continue; // sent by me
      if (chat.muted) continue; // muted this chat
      if (ref.read(openChatIdProvider) == chat.id) continue; // already viewing

      _fire(service: service, currentUid: currentUid, chat: chat, last: last);
    }

    // Cap the dedupe set; the default Set is insertion-ordered, so drop oldest.
    while (seen.length > 300) {
      seen.remove(seen.first);
    }
  }, fireImmediately: true);
});

Future<void> _fire({
  required NotificationService service,
  required String currentUid,
  required Chat chat,
  required Message last,
}) async {
  final title = _title(currentUid, chat, last.senderId);
  final text = last.type == MessageType.text ? last.text : last.preview;
  final body = text.isEmpty
      ? 'new message'
      : (text.length > 80 ? '${text.substring(0, 80)}…' : text);
  await service.showMessage(chatId: chat.id, title: title, body: body);
}

String _title(String currentUid, Chat chat, String senderId) {
  // 1:1 → the sender's username (which is their name).
  if (!chat.isGroup) return senderId;
  if (chat.title.isNotEmpty) return chat.title;

  // No group name → comma-join other members, truncated to 2 + "and N others".
  final others = chat.memberIds.where((m) => m != currentUid).toList();
  if (others.length <= 2) {
    return others.isEmpty ? 'group chat' : others.join(', ');
  }
  final rest = others.length - 2;
  return '${others.take(2).join(', ')} and $rest other${rest == 1 ? '' : 's'}';
}
