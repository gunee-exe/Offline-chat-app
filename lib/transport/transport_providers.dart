import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'transport_service.dart';

/// Owns the single [TransportService] (embedded server + peer connections) for
/// the app's lifetime.
final transportServiceProvider = Provider<TransportService>((ref) {
  final svc = TransportService();
  ref.onDispose(svc.dispose);
  return svc;
});
