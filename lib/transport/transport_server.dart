import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'rate_limiter.dart';

/// This device's embedded server. Serves two routes over the LAN:
///  - `GET /ws`         → upgrade to a WebSocket for message envelopes
///  - `GET /file/{id}`  → stream a shared file (handler injected by Step 7)
/// Binds to an OS-chosen free port; that port is what mDNS advertises.
///
/// v1 is plaintext (`ws://`/`http://`). TLS is a documented future upgrade
/// (pass a SecurityContext to `shelf_io.serve`).
class TransportServer {
  TransportServer({
    required this.onConnection,
    this.fileHandler,
    RateLimiter? limiter,
  }) : limiter = limiter ?? RateLimiter();

  /// Called with each newly-accepted inbound WebSocket.
  final void Function(WebSocketChannel channel) onConnection;

  /// Handles `GET /file/{id}` (set by the files layer). Null → 404.
  final Handler? fileHandler;

  final RateLimiter limiter;

  HttpServer? _server;
  int get port => _server?.port ?? 0;

  Future<int> start() async {
    final wsHandler = webSocketHandler((WebSocketChannel channel, String? _) {
      onConnection(channel);
    });

    handler(Request req) {
      final segs = req.url.pathSegments;
      if (segs.isNotEmpty && segs.first == 'ws') {
        return wsHandler(req);
      }
      if (segs.isNotEmpty && segs.first == 'file' && fileHandler != null) {
        return fileHandler!(req);
      }
      return Response.notFound('not found');
    }

    final pipeline =
        const Pipeline().addMiddleware(limiter.middleware).addHandler(handler);

    _server = await shelf_io.serve(pipeline, InternetAddress.anyIPv4, 0);
    return _server!.port;
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }
}
