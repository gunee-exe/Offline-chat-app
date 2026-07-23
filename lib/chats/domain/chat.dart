import 'package:flutter/foundation.dart';

import 'message.dart';

/// A conversation — either 1:1 or a group. Unlike Textify (where unread/muted
/// were per-user maps in a shared Firestore doc), here everything is local to
/// this device, so [unreadCount] and [muted] are plain values.
///
/// For 1:1 chats [title] is empty and the UI resolves the other person's name
/// from their username.
@immutable
class Chat {
  const Chat({
    required this.id,
    required this.title,
    required this.memberIds,
    this.isGroup = false,
    this.photoUrl,
    this.lastMessage,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.muted = false,
  });

  final String id;
  final String title;

  /// Usernames of everyone in the conversation (including me).
  final List<String> memberIds;
  final bool isGroup;
  final String? photoUrl;
  final Message? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool muted;

  DateTime get sortTime =>
      lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  /// The other participant in a 1:1 chat (empty for groups / self-only).
  String otherMemberId(String currentUser) => memberIds.firstWhere(
        (m) => m != currentUser,
        orElse: () => currentUser,
      );

  Chat copyWith({
    String? title,
    List<String>? memberIds,
    Message? lastMessage,
    DateTime? lastMessageAt,
    int? unreadCount,
    bool? muted,
  }) =>
      Chat(
        id: id,
        title: title ?? this.title,
        memberIds: memberIds ?? this.memberIds,
        isGroup: isGroup,
        photoUrl: photoUrl,
        lastMessage: lastMessage ?? this.lastMessage,
        lastMessageAt: lastMessageAt ?? this.lastMessageAt,
        unreadCount: unreadCount ?? this.unreadCount,
        muted: muted ?? this.muted,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'memberIds': memberIds,
        'isGroup': isGroup,
        if (photoUrl != null) 'photoUrl': photoUrl,
        if (lastMessage != null) 'lastMessage': lastMessage!.toJson(),
        if (lastMessageAt != null)
          'lastMessageAt': lastMessageAt!.millisecondsSinceEpoch,
        'unreadCount': unreadCount,
        'muted': muted,
      };

  factory Chat.fromJson(Map<String, dynamic> m) => Chat(
        id: (m['id'] ?? '') as String,
        title: (m['title'] ?? '') as String,
        memberIds: List<String>.from(m['memberIds'] ?? const []),
        isGroup: (m['isGroup'] ?? false) as bool,
        photoUrl: m['photoUrl'] as String?,
        lastMessage: m['lastMessage'] is Map
            ? Message.fromJson(Map<String, dynamic>.from(m['lastMessage'] as Map))
            : null,
        lastMessageAt: m['lastMessageAt'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                (m['lastMessageAt'] as num).toInt()),
        unreadCount: (m['unreadCount'] as num?)?.toInt() ?? 0,
        muted: (m['muted'] ?? false) as bool,
      );
}
