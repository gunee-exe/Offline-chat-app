import 'package:flutter/foundation.dart';

import '../chats/domain/app_user.dart';

/// A device currently discoverable on the WiFi via mDNS. Identified by
/// username (chosen at setup) and reachable at [host]:[port] — the address of
/// that device's embedded server.
@immutable
class OnlinePeer {
  const OnlinePeer({
    required this.username,
    required this.host,
    required this.port,
    required this.lastSeen,
  });

  final String username;
  final String host;
  final int port;
  final DateTime lastSeen;

  /// Stable key for a peer on the network (a device is one host:port).
  String get id => '$host:$port';

  /// The peer as a chat-layer [AppUser] (username is the identity).
  AppUser asAppUser() => AppUser.fromUsername(username);

  OnlinePeer copyWith({DateTime? lastSeen}) => OnlinePeer(
        username: username,
        host: host,
        port: port,
        lastSeen: lastSeen ?? this.lastSeen,
      );
}
