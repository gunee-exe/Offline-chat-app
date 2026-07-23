import 'package:flutter/foundation.dart';

/// The kind of payload a [Message] carries. `text` for chat, `file` for a
/// shared file (Step 7). The media types are kept for UI parity with Textify.
enum MessageType { text, image, video, audio, file }

MessageType _typeFromName(String? name) => switch (name) {
      'image' => MessageType.image,
      'video' => MessageType.video,
      'audio' => MessageType.audio,
      'file' => MessageType.file,
      _ => MessageType.text,
    };

String _typeName(MessageType t) => switch (t) {
      MessageType.image => 'image',
      MessageType.video => 'video',
      MessageType.audio => 'audio',
      MessageType.file => 'file',
      MessageType.text => 'text',
    };

/// A snapshot of the message being replied to, denormalized onto the reply so
/// the quote still renders even if the original is later deleted. Set only at
/// message creation. Already map-based in Textify — reused as-is.
@immutable
class ReplyRef {
  const ReplyRef({
    required this.messageId,
    required this.senderName,
    required this.snippet,
  });

  final String messageId;
  final String senderName;
  final String snippet;

  Map<String, dynamic> toMap() => {
        'messageId': messageId,
        'senderName': senderName,
        'snippet': snippet,
      };

  factory ReplyRef.fromMap(Map<String, dynamic> m) => ReplyRef(
        messageId: (m['messageId'] ?? '') as String,
        senderName: (m['senderName'] ?? '') as String,
        snippet: (m['snippet'] ?? '') as String,
      );
}

@immutable
class Message {
  const Message({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.type,
    required this.sentAt,
    this.text = '',
    this.mediaPath,
    this.audioDuration,
    this.replyTo,
    this.reactions = const {},
    this.fileId,
    this.fileName,
    this.fileSize,
    this.fileMime,
  });

  final String id;
  final String chatId;

  /// The sender's username (identity in this app).
  final String senderId;
  final MessageType type;
  final DateTime sentAt;
  final String text;

  /// Local path of a downloaded attachment (set once a file finishes saving).
  final String? mediaPath;
  final Duration? audioDuration;

  /// The quoted message this one replies to, if any.
  final ReplyRef? replyTo;

  /// username → emoji. Each user has at most one reaction on a message.
  final Map<String, String> reactions;

  // ---- File-share metadata (type == file) --------------------------------
  final String? fileId;
  final String? fileName;
  final int? fileSize;
  final String? fileMime;

  Message copyWith({
    String? mediaPath,
    Map<String, String>? reactions,
  }) =>
      Message(
        id: id,
        chatId: chatId,
        senderId: senderId,
        type: type,
        sentAt: sentAt,
        text: text,
        mediaPath: mediaPath ?? this.mediaPath,
        audioDuration: audioDuration,
        replyTo: replyTo,
        reactions: reactions ?? this.reactions,
        fileId: fileId,
        fileName: fileName,
        fileSize: fileSize,
        fileMime: fileMime,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'chatId': chatId,
        'senderId': senderId,
        'type': _typeName(type),
        'sentAt': sentAt.millisecondsSinceEpoch,
        'text': text,
        if (mediaPath != null) 'mediaPath': mediaPath,
        if (audioDuration != null) 'audioDurationMs': audioDuration!.inMilliseconds,
        if (replyTo != null) 'replyTo': replyTo!.toMap(),
        'reactions': reactions,
        if (fileId != null) 'fileId': fileId,
        if (fileName != null) 'fileName': fileName,
        if (fileSize != null) 'fileSize': fileSize,
        if (fileMime != null) 'fileMime': fileMime,
      };

  factory Message.fromJson(Map<String, dynamic> m) => Message(
        id: (m['id'] ?? '') as String,
        chatId: (m['chatId'] ?? '') as String,
        senderId: (m['senderId'] ?? '') as String,
        type: _typeFromName(m['type'] as String?),
        sentAt: DateTime.fromMillisecondsSinceEpoch(
            (m['sentAt'] as num?)?.toInt() ?? 0),
        text: (m['text'] ?? '') as String,
        mediaPath: m['mediaPath'] as String?,
        audioDuration: m['audioDurationMs'] == null
            ? null
            : Duration(milliseconds: (m['audioDurationMs'] as num).toInt()),
        replyTo: m['replyTo'] is Map
            ? ReplyRef.fromMap(Map<String, dynamic>.from(m['replyTo'] as Map))
            : null,
        reactions: m['reactions'] is Map
            ? (m['reactions'] as Map)
                .map((k, v) => MapEntry(k as String, '$v'))
            : const {},
        fileId: m['fileId'] as String?,
        fileName: m['fileName'] as String?,
        fileSize: (m['fileSize'] as num?)?.toInt(),
        fileMime: m['fileMime'] as String?,
      );

  /// Whether this message's payload is an image (renders inline / previews
  /// full-screen). True for image messages and for files with an image mime or
  /// extension.
  bool get isImage {
    if (type == MessageType.image) return true;
    if (fileMime != null && fileMime!.startsWith('image/')) return true;
    final name = fileName ?? mediaPath ?? '';
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    return const {'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'heic'}
        .contains(ext);
  }

  /// A short preview used in the chat list and reply snippets.
  String get preview => switch (type) {
        MessageType.text => text,
        MessageType.image => 'photo',
        MessageType.video => 'video',
        MessageType.audio => 'voice message',
        MessageType.file => fileName ?? 'file',
      };
}
