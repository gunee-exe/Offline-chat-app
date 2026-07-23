import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../discovery/discovery_providers.dart';
import '../../discovery/discovery_service.dart';
import '../../files/file_providers.dart';
import '../../files/file_service.dart';
import '../../setup/data/setup_controller.dart';
import '../../transport/envelope.dart';
import '../../transport/transport_providers.dart';
import '../../transport/transport_service.dart';
import '../domain/app_user.dart';
import '../domain/chat.dart';
import '../domain/message.dart';
import 'local_store.dart';

/// The LAN-backed replacement for Textify's Firestore `ChatRepository`. Same
/// public interface (method names + return types), so the reused chat UI plugs
/// in unchanged — only the guts differ: an in-memory store (persisted to disk)
/// fed by the transport layer, with the per-chat bookkeeping (last message,
/// unread counts) that Firestore used to do for us done by hand.
class LocalChatRepository {
  LocalChatRepository({
    required this.currentUsername,
    required TransportService transport,
    required DiscoveryService discovery,
    required LocalStore store,
    required FileService fileService,
  })  : _transport = transport,
        _discovery = discovery,
        _store = store,
        _fileService = fileService {
    _ready = _init();
  }

  final String currentUsername;
  final TransportService _transport;
  final DiscoveryService _discovery;
  final LocalStore _store;
  final FileService _fileService;

  final _uuid = const Uuid();
  final _chats = <String, Chat>{};
  final _messages = <String, List<Message>>{};

  final _chatsController = StreamController<List<Chat>>.broadcast();
  final _messageControllers = <String, StreamController<List<Message>>>{};

  StreamSubscription<Envelope>? _inboundSub;
  late final Future<void> _ready;

  Future<void> _init() async {
    final chats = await _store.loadChats();
    for (final c in chats) {
      _chats[c.id] = c;
      _messages[c.id] = await _store.loadMessages(c.id);
    }
    _inboundSub = _transport.inbound.listen(_onEnvelope);
    _emitChats();
  }

  /// Deterministic id for a 1:1 chat so the same pair never gets two chats.
  static String directChatId(String a, String b) {
    final pair = [a, b]..sort();
    return '${pair[0]}__${pair[1]}';
  }

  // ---- Reads (each replays the current snapshot, then live updates) --------

  Stream<List<Chat>> watchChats() async* {
    await _ready;
    yield _sortedChats();
    yield* _chatsController.stream;
  }

  Stream<Chat?> watchChat(String chatId) async* {
    await _ready;
    yield _chats[chatId];
    yield* _chatsController.stream.map((_) => _chats[chatId]);
  }

  Stream<List<Message>> watchMessages(String chatId) async* {
    await _ready;
    yield _messageList(chatId);
    yield* _controllerFor(chatId).stream;
  }

  // ---- Writes --------------------------------------------------------------

  Future<String> startDirectChat(AppUser other) async {
    await _ready;
    final id = directChatId(currentUsername, other.id);
    if (!_chats.containsKey(id)) {
      _chats[id] = Chat(
        id: id,
        title: '',
        memberIds: [currentUsername, other.id],
        isGroup: false,
      );
      _messages.putIfAbsent(id, () => []);
      unawaited(_store.saveChats(_sortedChats()));
      _emitChats();
    }
    return id;
  }

  Future<String> createGroup({
    required String title,
    required List<String> memberIds,
  }) async {
    await _ready;
    final id = _uuid.v4();
    final members = {currentUsername, ...memberIds}.toList();
    _chats[id] = Chat(
      id: id,
      title: title.trim().isEmpty ? 'new group' : title.trim(),
      memberIds: members,
      isGroup: true,
      lastMessageAt: DateTime.now(),
    );
    _messages[id] = [];
    unawaited(_store.saveChats(_sortedChats()));
    _emitChats();

    // Tell every member about the group so they hold the same conversation.
    _fanOut(
      members,
      Envelope.now(
        type: EnvelopeType.groupInvite,
        senderUsername: currentUsername,
        payload: {'groupId': id, 'title': _chats[id]!.title, 'members': members},
      ),
    );
    return id;
  }

  Future<void> sendText({
    required String chatId,
    required List<String> memberIds,
    required String text,
    ReplyRef? replyTo,
  }) async {
    await _ready;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final msg = Message(
      id: _uuid.v4(),
      chatId: chatId,
      senderId: currentUsername,
      type: MessageType.text,
      sentAt: DateTime.now(),
      text: trimmed,
      replyTo: replyTo,
    );
    _appendMessage(msg); // optimistic local echo + bookkeeping

    _fanOut(
      memberIds,
      Envelope.now(
        type: EnvelopeType.text,
        senderUsername: currentUsername,
        payload: {
          'messageId': msg.id,
          'chatId': chatId,
          'text': trimmed,
          'sentAt': msg.sentAt.millisecondsSinceEpoch,
          if (replyTo != null) 'replyTo': replyTo.toMap(),
        },
      ),
    );
  }

  /// Offer a file to a conversation: register it locally (so peers can GET it),
  /// show a file bubble immediately, and fan out a `file_offer`.
  Future<void> sendFile({
    required String chatId,
    required List<String> memberIds,
    required String path,
    required String name,
    required int size,
    String? mime,
    MessageType type = MessageType.file,
  }) async {
    await _ready;
    final fileId = _fileService.registerFile(path: path, name: name, mime: mime);
    final msg = Message(
      id: _uuid.v4(),
      chatId: chatId,
      senderId: currentUsername,
      type: type, // image (renders inline) or file
      sentAt: DateTime.now(),
      fileId: fileId,
      fileName: name,
      fileSize: size,
      fileMime: mime,
      mediaPath: path, // sender already has the file locally
    );
    _appendMessage(msg);

    _fanOut(
      memberIds,
      Envelope.now(
        type: EnvelopeType.fileOffer,
        senderUsername: currentUsername,
        payload: {
          'messageId': msg.id,
          'chatId': chatId,
          'fileId': fileId,
          'filename': name,
          'size': size,
          'kind': type.name, // 'image' or 'file' — recipient renders accordingly
          if (mime != null) 'mime': mime,
        },
      ),
    );
  }

  /// Download the file offered by [messageId] from its (online) sender,
  /// streaming to disk, then update the message with the saved path. Returns
  /// the saved path, or null if there's nothing to fetch.
  Future<String?> downloadFile(String chatId, String messageId) async {
    await _ready;
    final list = _messages[chatId];
    if (list == null) return null;
    final i = list.indexWhere((m) => m.id == messageId);
    if (i < 0) return null;

    final msg = list[i];
    if (msg.fileId == null) return null;
    if (msg.mediaPath != null && File(msg.mediaPath!).existsSync()) {
      return msg.mediaPath; // already downloaded
    }

    final peer = _discovery.peerFor(msg.senderId);
    if (peer == null) {
      throw StateError('@${msg.senderId} is offline');
    }

    final path = await _fileService.download(
      host: peer.host,
      port: peer.port,
      fileId: msg.fileId!,
      suggestedName: msg.fileName ?? 'file',
    );

    final idx = list.indexWhere((m) => m.id == messageId);
    if (idx >= 0) {
      list[idx] = list[idx].copyWith(mediaPath: path);
      unawaited(_store.saveMessages(chatId, list));
      _emitMessages(chatId);
    }
    return path;
  }

  Future<void> setReaction({
    required String chatId,
    required String messageId,
    required String? emoji,
  }) async {
    await _ready;
    _applyReaction(chatId, messageId, currentUsername, emoji);

    final chat = _chats[chatId];
    if (chat != null) {
      _fanOut(
        chat.memberIds,
        Envelope.now(
          type: EnvelopeType.reaction,
          senderUsername: currentUsername,
          payload: {'chatId': chatId, 'messageId': messageId, 'emoji': emoji},
        ),
      );
    }
  }

  Future<void> markRead(String chatId) async {
    await _ready;
    final chat = _chats[chatId];
    if (chat == null || chat.unreadCount == 0) return;
    _chats[chatId] = chat.copyWith(unreadCount: 0);
    unawaited(_store.saveChats(_sortedChats()));
    _emitChats();
  }

  Future<void> toggleMute(String chatId, bool current) async {
    await _ready;
    final chat = _chats[chatId];
    if (chat == null) return;
    _chats[chatId] = chat.copyWith(muted: !current);
    unawaited(_store.saveChats(_sortedChats()));
    _emitChats();
  }

  // ---- Ingest (inbound envelopes from the transport) -----------------------

  void _onEnvelope(Envelope env) {
    switch (env.type) {
      case EnvelopeType.text:
        _ingestText(env);
      case EnvelopeType.reaction:
        _ingestReaction(env);
      case EnvelopeType.groupInvite:
        _ingestGroupInvite(env);
      case EnvelopeType.fileOffer:
        _ingestFileOffer(env);
      case EnvelopeType.unknown:
        break;
    }
  }

  void _ingestText(Envelope env) {
    final p = env.payload;
    final sender = env.senderUsername;
    final chatId =
        (p['chatId'] as String?) ?? directChatId(currentUsername, sender);
    _ensureChatFor(chatId, sender);

    final msg = Message(
      id: (p['messageId'] as String?) ?? _uuid.v4(),
      chatId: chatId,
      senderId: sender,
      type: MessageType.text,
      sentAt: DateTime.fromMillisecondsSinceEpoch(
          (p['sentAt'] as num?)?.toInt() ?? env.timestamp),
      text: (p['text'] as String?) ?? '',
      replyTo: p['replyTo'] is Map
          ? ReplyRef.fromMap(Map<String, dynamic>.from(p['replyTo'] as Map))
          : null,
    );
    _appendMessage(msg, incrementUnread: true);
  }

  void _ingestReaction(Envelope env) {
    final p = env.payload;
    final chatId = p['chatId'] as String?;
    final messageId = p['messageId'] as String?;
    if (chatId == null || messageId == null) return;
    _applyReaction(chatId, messageId, env.senderUsername, p['emoji'] as String?);
  }

  void _ingestFileOffer(Envelope env) {
    final p = env.payload;
    final sender = env.senderUsername;
    final chatId =
        (p['chatId'] as String?) ?? directChatId(currentUsername, sender);
    _ensureChatFor(chatId, sender);

    final kind = p['kind'] as String?;
    final msg = Message(
      id: (p['messageId'] as String?) ?? _uuid.v4(),
      chatId: chatId,
      senderId: sender,
      type: kind == 'image' ? MessageType.image : MessageType.file,
      sentAt: DateTime.fromMillisecondsSinceEpoch(env.timestamp),
      fileId: p['fileId'] as String?,
      fileName: p['filename'] as String?,
      fileSize: (p['size'] as num?)?.toInt(),
      fileMime: p['mime'] as String?,
    );
    _appendMessage(msg, incrementUnread: true);
  }

  void _ingestGroupInvite(Envelope env) {
    final p = env.payload;
    final id = p['groupId'] as String?;
    if (id == null) return;
    final members = List<String>.from(p['members'] ?? const []);
    if (!members.contains(currentUsername)) return;
    if (_chats.containsKey(id)) return;

    _chats[id] = Chat(
      id: id,
      title: (p['title'] as String?) ?? '',
      memberIds: members.isEmpty ? [currentUsername, env.senderUsername] : members,
      isGroup: true,
      lastMessageAt: DateTime.now(),
    );
    _messages.putIfAbsent(id, () => []);
    unawaited(_store.saveChats(_sortedChats()));
    _emitChats();
  }

  // ---- Shared internals ----------------------------------------------------

  /// Create the chat if we don't have it yet, inferring 1:1 vs group from
  /// whether the id matches the deterministic direct id for me+sender.
  void _ensureChatFor(String chatId, String sender) {
    if (_chats.containsKey(chatId)) return;
    final isDirect = chatId == directChatId(currentUsername, sender);
    _chats[chatId] = Chat(
      id: chatId,
      title: '',
      memberIds: isDirect
          ? [currentUsername, sender]
          : {currentUsername, sender}.toList(),
      isGroup: !isDirect,
    );
    _messages.putIfAbsent(chatId, () => []);
  }

  void _appendMessage(Message msg, {bool incrementUnread = false}) {
    _ensureChatFor(msg.chatId, msg.senderId);
    final list = _messages.putIfAbsent(msg.chatId, () => []);
    if (list.any((m) => m.id == msg.id)) return; // dedupe redelivery
    list.add(msg);
    list.sort((a, b) => a.sentAt.compareTo(b.sentAt));

    final chat = _chats[msg.chatId]!;
    final unread = incrementUnread ? chat.unreadCount + 1 : chat.unreadCount;
    _chats[msg.chatId] = chat.copyWith(
      lastMessage: msg,
      lastMessageAt: msg.sentAt,
      unreadCount: unread,
    );

    unawaited(_store.saveMessages(msg.chatId, list));
    unawaited(_store.saveChats(_sortedChats()));
    _emitMessages(msg.chatId);
    _emitChats();
  }

  void _applyReaction(
      String chatId, String messageId, String user, String? emoji) {
    final list = _messages[chatId];
    if (list == null) return;
    final i = list.indexWhere((m) => m.id == messageId);
    if (i < 0) return;

    final reactions = Map<String, String>.from(list[i].reactions);
    if (emoji == null) {
      reactions.remove(user);
    } else {
      reactions[user] = emoji;
    }
    list[i] = list[i].copyWith(reactions: reactions);
    unawaited(_store.saveMessages(chatId, list));
    _emitMessages(chatId);
  }

  /// Send [env] to every member except me, skipping anyone offline (no
  /// store-and-forward — this is the group mesh fan-out for 1:1 and groups).
  void _fanOut(List<String> memberIds, Envelope env) {
    for (final username in memberIds) {
      if (username == currentUsername) continue;
      final peer = _discovery.peerFor(username);
      if (peer != null) _transport.send(peer, env);
    }
  }

  List<Chat> _sortedChats() {
    final list = _chats.values.toList()
      ..sort((a, b) => b.sortTime.compareTo(a.sortTime));
    return list;
  }

  List<Message> _messageList(String chatId) =>
      List<Message>.of(_messages[chatId] ?? const []);

  StreamController<List<Message>> _controllerFor(String chatId) =>
      _messageControllers.putIfAbsent(
        chatId,
        () => StreamController<List<Message>>.broadcast(),
      );

  void _emitChats() {
    if (!_chatsController.isClosed) _chatsController.add(_sortedChats());
  }

  void _emitMessages(String chatId) {
    final c = _messageControllers[chatId];
    if (c != null && !c.isClosed) c.add(_messageList(chatId));
  }

  Future<void> dispose() async {
    await _inboundSub?.cancel();
    for (final c in _messageControllers.values) {
      await c.close();
    }
    await _chatsController.close();
  }
}

// ---- Providers (same names the reused chat UI expects) ---------------------

final chatRepositoryProvider = Provider<LocalChatRepository?>((ref) {
  final username = ref.watch(currentUsernameProvider);
  if (username == null) return null;
  final repo = LocalChatRepository(
    currentUsername: username,
    transport: ref.watch(transportServiceProvider),
    discovery: ref.watch(discoveryServiceProvider),
    store: LocalStore(),
    fileService: ref.watch(fileServiceProvider),
  );
  ref.onDispose(repo.dispose);
  return repo;
});

final chatsStreamProvider = StreamProvider<List<Chat>>((ref) {
  final repo = ref.watch(chatRepositoryProvider);
  if (repo == null) return Stream.value(const []);
  return repo.watchChats();
});

final chatProvider = StreamProvider.family<Chat?, String>((ref, chatId) {
  final repo = ref.watch(chatRepositoryProvider);
  if (repo == null) return Stream.value(null);
  return repo.watchChat(chatId);
});

final chatMessagesProvider =
    StreamProvider.family<List<Message>, String>((ref, chatId) {
  final repo = ref.watch(chatRepositoryProvider);
  if (repo == null) return Stream.value(const []);
  return repo.watchMessages(chatId);
});

final unreadTotalProvider = Provider<int>((ref) {
  final chats = ref.watch(chatsStreamProvider).valueOrNull ?? const [];
  return chats.fold<int>(0, (total, c) => total + c.unreadCount);
});

/// The chat currently open on screen (set by ChatDetailScreen); we never
/// notify for it.
final openChatIdProvider = StateProvider<String?>((ref) => null);
