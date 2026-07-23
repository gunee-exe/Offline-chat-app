import 'dart:io';

import 'package:shelf/shelf.dart';

/// Per-source-IP token-bucket rate limiter, applied as shelf middleware. Each
/// IP gets a bucket of [capacity] tokens that refills at [refillPerSecond].
/// Every request (WS upgrade or file GET) spends one token; an empty bucket
/// yields HTTP 429 so one misbehaving device can't flood the server.
class RateLimiter {
  RateLimiter({this.capacity = 30, this.refillPerSecond = 10});

  final int capacity;
  final double refillPerSecond;

  final _buckets = <String, _Bucket>{};

  bool allow(String ip) {
    final now = DateTime.now();
    final bucket = _buckets.putIfAbsent(
      ip,
      () => _Bucket(tokens: capacity.toDouble(), last: now),
    );

    final elapsed = now.difference(bucket.last).inMilliseconds / 1000.0;
    bucket.tokens =
        (bucket.tokens + elapsed * refillPerSecond).clamp(0.0, capacity.toDouble());
    bucket.last = now;

    if (bucket.tokens < 1.0) return false;
    bucket.tokens -= 1.0;
    return true;
  }

  Middleware get middleware => (Handler inner) {
        return (Request request) {
          final ip = _clientIp(request);
          if (!allow(ip)) {
            return Response(429, body: 'slow down');
          }
          return inner(request);
        };
      };

  static String _clientIp(Request request) {
    final info =
        request.context['shelf.io.connection_info'] as HttpConnectionInfo?;
    return info?.remoteAddress.address ?? 'unknown';
  }
}

class _Bucket {
  _Bucket({required this.tokens, required this.last});
  double tokens;
  DateTime last;
}
