part of '../builtin_commands.dart';

class _ServeCommand extends Command {
  final Application application;
  _ServeCommand(this.application);
  @override
  String get signature => 'serve {--host=} {--port=} {--tries=}';
  @override
  String get description => 'Serve the application on the Dart HTTP server';

  @override
  Future<int> handle() async {
    final host = (option('host') as String?) ??
        Env.getString('SERVER_HOST', '127.0.0.1');
    final explicitPortStr = option('port') as String?;
    final hasExplicitPort =
        explicitPortStr != null && explicitPortStr.isNotEmpty;
    final basePort = hasExplicitPort
        ? (int.tryParse(explicitPortStr) ?? 8000)
        : Env.getInt('SERVER_PORT', 8000);
    final tries =
        int.tryParse((option('tries') as String?) ?? '') ?? 10;

    final maxAttempts = hasExplicitPort ? 1 : (tries < 1 ? 1 : tries + 1);
    HttpServer? server;

    for (var offset = 0; offset < maxAttempts; offset++) {
      final candidatePort = basePort + offset;
      try {
        server = await application.serve(host: host, port: candidatePort);
        break;
      } on SocketException catch (e) {
        final isLastAttempt = offset + 1 >= maxAttempts;
        if (isLastAttempt) {
          error(
              'Failed to listen on $host:$candidatePort (${e.osError?.message ?? e.message}).');
          return 1;
        }
        warn('Port $candidatePort is already in use, trying ${candidatePort + 1}...');
      }
    }

    if (server == null) return 1;

    info('Server running on [http://${server.address.host}:${server.port}].');
    info('Press Ctrl+C to stop the server.');
    await ProcessSignal.sigint.watch().first;
    await server.close();
    return 0;
  }
}
