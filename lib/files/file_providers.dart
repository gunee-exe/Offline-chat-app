import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../transport/transport_providers.dart';
import 'file_service.dart';

/// The single [FileService], wired to serve `GET /file/{id}` on the transport
/// server. Reading this provider installs the handler on the server.
final fileServiceProvider = Provider<FileService>((ref) {
  final svc = FileService();
  ref.watch(transportServiceProvider).fileHandler = svc.handler;
  return svc;
});
