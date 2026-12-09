part of 'console.dart';

/// Artisan Console Application (`Illuminate\Console\Application`).
class ConsoleApplication {
  final dynamic app;
  final Map<String, Command> _commands = {};
  CommandOutput lastOutput = CommandOutput(writeToStdout: false);

  ConsoleApplication(this.app) {
    register(_ListCommandsCommand(this));
  }

  void register(Command command) {
    _commands[command.name] = command;
  }

  ClosureCommand command(
    String signature,
    FutureOr<dynamic> Function(ClosureCommand cmd) callback,
  ) {
    final cmd = ClosureCommand(signature, callback);
    register(cmd);
    return cmd;
  }

  Map<String, Command> all() => Map.unmodifiable(_commands);

  Future<int> call(String commandLine, {CommandOutput? output}) async {
    final parts = commandLine.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) {
      return await run(['list'], output: output);
    }
    return await run(parts, output: output);
  }

  Future<int> run(List<String> argv, {CommandOutput? output}) async {
    final out = output ?? CommandOutput(writeToStdout: false);
    lastOutput = out;

    final commandName = argv.isEmpty ? 'list' : argv.first;
    final args = argv.length > 1 ? argv.sublist(1) : const <String>[];

    final cmd = _commands[commandName];
    if (cmd == null) {
      out.error('Command "$commandName" is not defined.');
      return 1;
    }

    return await cmd.run(args, out, app);
  }
}

class _ListCommandsCommand extends Command {
  final ConsoleApplication artisan;
  _ListCommandsCommand(this.artisan);

  @override
  String get signature => 'list';

  @override
  String get description => 'List commands';

  @override
  int handle() {
    line('Laravel Dart Artisan');
    line('');
    line('Available commands:');
    final names = artisan.all().keys.toList()..sort();
    for (final n in names) {
      final cmd = artisan.all()[n]!;
      line('  ${n.padRight(22)} ${cmd.description}');
    }
    return 0;
  }
}
