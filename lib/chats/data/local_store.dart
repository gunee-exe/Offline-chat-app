import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/chat.dart';
import '../domain/message.dart';

/// On-disk persistence for chat history, as plain JSON files under the app's
/// documents directory. Chosen over a database package for zero dependency
/// risk and full control; each blob is just bytes, so at-rest encryption (a
/// deferred nice-to-have) can be layered on later by wrapping read/write.
///
///  - `chats.json`        → the chat index (list of [Chat])
///  - `msg_<chatId>.json` → the messages for one chat
class LocalStore {
  Directory? _dir;

  Future<Directory> _directory() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/lanchat');
    if (!await dir.exists()) await dir.create(recursive: true);
    return _dir = dir;
  }

  Future<File> _chatsFile() async =>
      File('${(await _directory()).path}/chats.json');

  Future<File> _messagesFile(String chatId) async =>
      File('${(await _directory()).path}/msg_$chatId.json');

  Future<List<Chat>> loadChats() async {
    try {
      final file = await _chatsFile();
      if (!await file.exists()) return [];
      final data = jsonDecode(await file.readAsString()) as List;
      return data
          .map((e) => Chat.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveChats(List<Chat> chats) async {
    try {
      final file = await _chatsFile();
      await file.writeAsString(jsonEncode(chats.map((c) => c.toJson()).toList()));
    } catch (_) {}
  }

  Future<List<Message>> loadMessages(String chatId) async {
    try {
      final file = await _messagesFile(chatId);
      if (!await file.exists()) return [];
      final data = jsonDecode(await file.readAsString()) as List;
      return data
          .map((e) => Message.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMessages(String chatId, List<Message> messages) async {
    try {
      final file = await _messagesFile(chatId);
      await file
          .writeAsString(jsonEncode(messages.map((m) => m.toJson()).toList()));
    } catch (_) {}
  }

  /// Wipe all chat history (used by Settings → clear all local data).
  Future<void> clear() async {
    try {
      final dir = await _directory();
      if (await dir.exists()) await dir.delete(recursive: true);
      _dir = null;
    } catch (_) {}
  }
}
