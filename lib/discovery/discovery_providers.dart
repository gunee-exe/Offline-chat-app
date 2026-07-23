import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../setup/data/setup_controller.dart';
import '../transport/transport_providers.dart';
import 'discovery_service.dart';
import 'online_peer.dart';

/// Owns the single [DiscoveryService] for the app's lifetime.
final discoveryServiceProvider = Provider<DiscoveryService>((ref) {
  final svc = DiscoveryService();
  ref.onDispose(svc.dispose);
  return svc;
});

/// Brings the whole LAN stack up once we have a username: start the transport
/// server (which picks a free port), then advertise that port via mDNS and
/// start browsing. Kept alive at the app root so we keep receiving messages on
/// every screen. Returns the server port.
final networkStartProvider = FutureProvider<int?>((ref) async {
  final username = ref.watch(currentUsernameProvider);
  if (username == null) return null;

  final transport = ref.watch(transportServiceProvider);
  final port = await transport.start(username);

  final discovery = ref.watch(discoveryServiceProvider);
  await discovery.ensureStarted(username: username, port: port);
  return port;
});

/// The live "who's online" list. Depends on [networkStartProvider] to ensure
/// the stack is up. Watched by the Online-now tab.
final onlinePeersProvider = StreamProvider<List<OnlinePeer>>((ref) {
  ref.watch(networkStartProvider); // ensure transport + discovery are starting
  final discovery = ref.watch(discoveryServiceProvider);
  return discovery.peers;
});
