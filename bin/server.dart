import 'dart:io';

import 'package:laravel_dart/bootstrap/app.dart';

/// Port of `public/index.php` standalone Dart HTTP server entrypoint.
Future<void> main(List<String> args) async {
  final app = createApplication();
  final host = Platform.environment['HOST'] ?? '127.0.0.1';
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8000;

  try {
    final server = await app.serve(host: host, port: port);
    stdout.writeln(
        'Laravel Dart server running at http://${server.address.host}:${server.port}');
  } on SocketException catch (e) {
    stderr.writeln(
        'Failed to start server on $host:$port (${e.osError?.message ?? e.message}).');
    app.terminate();
    exit(1);
  }
}
