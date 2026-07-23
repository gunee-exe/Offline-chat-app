import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:nsd/nsd.dart';

import 'online_peer.dart';

/// Advertises this device on the WiFi and browses for others, using mDNS via
/// the `nsd` package. Exposes a live [peers] stream for the "Online now" list.
///
/// Service type is `_lanchat._tcp`. The username rides along in a TXT record;
/// the advertised port is where this device's embedded server listens.
class DiscoveryService {
  DiscoveryService();

  /// mDNS service type. The label ("lanchat") must be 1–15 chars.
  static const _serviceType = '_lanchat._tcp';

  Registration? _registration;
  Discovery? _discovery;

  String? _selfUsername;
  int? _selfPort;
  bool _starting = false;

  final _peers = <String, OnlinePeer>{}; // keyed by host:port
  final _controller = StreamController<List<OnlinePeer>>.broadcast();
  Timer? _resweep;

  /// The live list of peers, most recently seen first. Replays the current
  /// snapshot to new listeners so the UI always converges.
  Stream<List<OnlinePeer>> get peers async* {
    yield _snapshot();
    yield* _controller.stream;
  }

  /// Idempotent: safe to call repeatedly (e.g. every provider rebuild). [port]
  /// is this device's transport-server port — the address we advertise.
  Future<void> ensureStarted({
    required String username,
    required int port,
  }) async {
    if (_registration != null || _starting) return;
    _starting = true;
    try {
      _selfUsername = username;
      _selfPort = port;

      _registration = await register(
        Service(
          name: username,
          type: _serviceType,
          port: _selfPort,
          txt: {'username': Uint8List.fromList(utf8.encode(username))},
        ),
      );

      // ipLookupType.v4 resolves each service to a real IPv4 address we can
      // open a socket to.
      _discovery = await startDiscovery(
        _serviceType,
        ipLookupType: IpLookupType.v4,
      );
      _discovery!.addServiceListener(_onService);

      // Periodic re-emit so late subscribers get the current list.
      _resweep = Timer.periodic(const Duration(seconds: 3), (_) => _emit());
    } finally {
      _starting = false;
    }
  }

  void _onService(Service service, ServiceStatus status) {
    final peer = _toPeer(service);
    if (peer == null) return;

    // Skip our own advertisement (same port on this device).
    if (peer.port == _selfPort && peer.username == _selfUsername) return;

    switch (status) {
      case ServiceStatus.found:
        _peers[peer.id] = peer;
        _emit();
      case ServiceStatus.lost:
        _peers.remove(peer.id);
        _emit();
    }
  }

  OnlinePeer? _toPeer(Service service) {
    final port = service.port;
    if (port == null) return null;

    final host = service.addresses?.isNotEmpty == true
        ? service.addresses!.first.address
        : service.host;
    if (host == null || host.isEmpty) return null;

    final txt = service.txt?['username'];
    final username = (txt != null && txt.isNotEmpty)
        ? utf8.decode(txt)
        : (service.name ?? 'unknown');

    return OnlinePeer(
      username: username,
      host: host,
      port: port,
      lastSeen: DateTime.now(),
    );
  }

  List<OnlinePeer> _snapshot() {
    final list = _peers.values.toList()
      ..sort((a, b) => a.username.compareTo(b.username));
    return list;
  }

  /// Current address for [username], or null if that peer isn't visible now.
  /// Used by the chat repository to route/send (offline members are skipped).
  OnlinePeer? peerFor(String username) {
    for (final p in _peers.values) {
      if (p.username == username) return p;
    }
    return null;
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(_snapshot());
  }

  Future<void> dispose() async {
    _resweep?.cancel();
    final discovery = _discovery;
    final registration = _registration;
    _discovery = null;
    _registration = null;
    if (discovery != null) {
      try {
        await stopDiscovery(discovery);
      } catch (_) {}
    }
    if (registration != null) {
      try {
        await unregister(registration);
      } catch (_) {}
    }
    await _controller.close();
  }
}
