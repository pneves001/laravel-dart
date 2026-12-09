part of '../builtin_commands.dart';

class _ReverbStartCommand extends Command {
  final Application application;
  _ReverbStartCommand(this.application);

  @override
  String get signature => 'reverb:start {--host=} {--port=}';

  @override
  String get description => 'Start the Reverb WebSocket server';

  @override
  Future<int> handle() async {
    final host = (option('host') as String?) ??
        (application.config.get<String>('reverb.host') ?? '0.0.0.0');
    final port = int.tryParse((option('port') as String?) ?? '') ??
        (application.config.get<int>('reverb.port') ?? 8080);

    try {
      final server = await application.reverbServer.start(host: host, port: port);
      info('Starting Reverb server on [${server.address.host}:${server.port}].');
      info('Press Ctrl+C to stop the server.');
      await ProcessSignal.sigint.watch().first;
      await application.reverbServer.stop();
      return 0;
    } on SocketException catch (e) {
      error(
          'Failed to start Reverb server on $host:$port (${e.osError?.message ?? e.message}).');
      return 1;
    }
  }
}

class _ReverbInstallCommand extends Command {
  final Application application;
  _ReverbInstallCommand(this.application);

  @override
  String get signature => 'reverb:install';

  @override
  String get description => 'Install Reverb environment variables and configuration';

  @override
  int handle() {
    final appId = (100000 + DateTime.now().millisecondsSinceEpoch % 900000).toString();
    final appKey = Str.random(20).toLowerCase();
    final appSecret = Str.random(20).toLowerCase();

    final envFile = File(application.path('.env'));
    if (!envFile.existsSync()) {
      final example = File(application.path('.env.example'));
      if (example.existsSync()) {
        example.copySync(envFile.path);
      } else {
        envFile.writeAsStringSync('');
      }
    }

    var content = envFile.readAsStringSync();
    if (!content.contains('REVERB_APP_ID=')) {
      content = '$content\n'
          'REVERB_APP_ID=$appId\n'
          'REVERB_APP_KEY=$appKey\n'
          'REVERB_APP_SECRET=$appSecret\n'
          'REVERB_HOST="localhost"\n'
          'REVERB_PORT=8080\n'
          'REVERB_SCHEME=http\n';
      envFile.writeAsStringSync(content);
    }

    info('Reverb installed successfully.');
    return 0;
  }
}
