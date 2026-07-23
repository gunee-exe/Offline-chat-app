import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shelf/shelf.dart';
import 'package:uuid/uuid.dart';

/// Serves outgoing files and downloads incoming ones over the embedded server.
///
/// Sender side: register a picked file → get a UUID `fileId` → announce it in a
/// `file_offer`. The `GET /file/{id}` handler streams the file straight from
/// disk. Two guards: the id must be a real UUID (path-traversal protection) and
/// each id is served **once**, then expired.
///
/// Recipient side: [download] streams `GET /file/{id}` to a local file without
/// buffering it in memory.
class FileService {
  final _uuid = const Uuid();
  final _served = <String, _ServedFile>{};

  static final _uuidRe = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// Register a local file to be served and return its `fileId`.
  String registerFile({
    required String path,
    required String name,
    String? mime,
  }) {
    final id = _uuid.v4();
    _served[id] = _ServedFile(path: path, name: name, mime: mime);
    return id;
  }

  /// shelf handler for `GET /file/{id}`, mounted on the transport server.
  Future<Response> handler(Request request) async {
    final segs = request.url.pathSegments;
    if (segs.length != 2 || segs.first != 'file') {
      return Response.notFound('not found');
    }
    final id = segs[1];

    // Path-traversal guard: only ever accept a plain UUID, never a path.
    if (!_uuidRe.hasMatch(id)) {
      return Response.forbidden('invalid file id');
    }

    final served = _served[id];
    if (served == null) return Response.notFound('file no longer available');

    final file = File(served.path);
    if (!await file.exists()) {
      _served.remove(id);
      return Response.notFound('file no longer available');
    }

    final length = await file.length();
    // Expire after this download so the endpoint isn't left open.
    _served.remove(id);

    return Response.ok(
      file.openRead(), // streamed from disk, not buffered
      headers: {
        'content-type': served.mime ?? 'application/octet-stream',
        'content-length': '$length',
        'content-disposition': 'attachment; filename="${served.name}"',
      },
    );
  }

  /// Stream `GET http://host:port/file/{fileId}` straight to a local file.
  /// Returns the saved path.
  Future<String> download({
    required String host,
    required int port,
    required String fileId,
    required String suggestedName,
  }) async {
    final client = HttpClient();
    try {
      final uri = Uri.parse('http://$host:$port/file/$fileId');
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('download failed (${response.statusCode})');
      }

      final baseDir = await getApplicationDocumentsDirectory();
      final downloads = Directory('${baseDir.path}/downloads');
      if (!await downloads.exists()) await downloads.create(recursive: true);

      // Prefix with a short random id so distinct files never collide.
      final safeName = _sanitize(suggestedName);
      final file =
          File('${downloads.path}/${fileId.substring(0, 8)}_$safeName');

      final sink = file.openWrite();
      await response.pipe(sink); // streams to disk (also closes the sink)
      return file.path;
    } finally {
      client.close();
    }
  }

  String _sanitize(String name) {
    final base = name.split(RegExp(r'[\\/]')).last;
    final cleaned = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return cleaned.isEmpty ? 'file' : cleaned;
  }
}

class _ServedFile {
  _ServedFile({required this.path, required this.name, this.mime});
  final String path;
  final String name;
  final String? mime;
}
