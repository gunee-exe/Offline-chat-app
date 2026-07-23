import 'dart:async';

import 'package:shelf/shelf.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../discovery/online_peer.dart';
import 'envelope.dart';
import 'transport_server.dart';

/// Owns the embedded server and all peer connections. Connections are keyed by
/// username and reused in both directions (WebSocket is full-duplex): when a
/// peer dials us, we remember their socket and send replies back down it rather
/// than dialing a fresh one.
class TransportService {
  TransportService();

  TransportServer? _server;
  int _port = 0;
  bool _started = false;

  /// Injected by the files layer (Step 7) to serve `GET /file/{id}`.
  Handler? fileHandler;

  final _channels = <String, WebSocketChannel>{};
  final _inbound = StreamController<Envelope>.broadcast();

  /// Per-connection message timestamps for a flood guard on open sockets.
  final _msgTimes = <WebSocketChannel, List<int>>{};
  static const _maxMessagesPerSecond = 40;

  int get port => _port;

  /// Live stream of every envelope received from any peer. The chat repository
  /// (Step 4) consumes this.
  Stream<Envelope> get inbound => _inbound.stream;

  Future<int> start(String username) async {
    if (_started) return _port;
    _started = true;
    _server = TransportServer(
      onConnection: (channel) => _attach(channel, null),
      fileHandler: (req) =>
          fileHandler?.call(req) ?? Response.notFound('no file handler'),
    );
    _port = await _server!.start();
    return _port;
  }

  /// Send [env] to [peer], reusing an open connection or dialing one.
  Future<void> send(OnlinePeer peer, Envelope env) async {
    var channel = _channels[peer.username];
    if (channel == null) {
      try {
        channel = IOWebSocketChannel.connect(
          Uri.parse('ws://${peer.host}:${peer.port}/ws'),
        );
      } catch (_) {
        return; // peer unreachable — drop (no store-and-forward)
      }
      _attach(channel, peer.username);
    }
    try {
      channel.sink.add(env.encode());
    } catch (_) {
      _detach(channel, peer.username);
    }
  }

  /// Wire up a channel's inbound stream. [knownUsername] is set for outbound
  /// connections; for inbound ones we learn it from the first envelope.
  void _attach(WebSocketChannel channel, String? knownUsername) {
    String? username = knownUsername;
    if (username != null) _channels[username] = channel;

    channel.stream.listen(
      (data) {
        if (!_allowMessage(channel)) return; // per-connection flood guard
        final env = Envelope.tryParse(data);
        if (env == null) return;
        username ??= env.senderUsername;
        _channels[username!] = channel; // associate / refresh
        _inbound.add(env);
      },
      onDone: () => _detach(channel, username),
      onError: (_) => _detach(channel, username),
      cancelOnError: true,
    );
  }

  void _detach(WebSocketChannel channel, String? username) {
    _msgTimes.remove(channel);
    if (username != null && identical(_channels[username], channel)) {
      _channels.remove(username);
    }
  }

  bool _allowMessage(WebSocketChannel channel) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final times = _msgTimes.putIfAbsent(channel, () => <int>[]);
    times.removeWhere((t) => now - t > 1000);
    if (times.length >= _maxMessagesPerSecond) return false;
    times.add(now);
    return true;
  }

  Future<void> dispose() async {
    for (final channel in _channels.values) {
      try {
        await channel.sink.close();
      } catch (_) {}
    }
    _channels.clear();
    _msgTimes.clear();
    await _server?.stop();
    await _inbound.close();
  }
}
