/// Illuminate\Console ported to Dart (Artisan CLI, Command, Schedule, BufferedOutput).
library;

import 'dart:async';
import 'dart:io';

import 'package:args/args.dart';

/// Captures or writes Artisan command output.
class CommandOutput {
  final StringBuffer _buffer = StringBuffer();
  final bool writeToStdout;

  CommandOutput({this.writeToStdout = true});

  void writeln([String line = '']) {
    _buffer.writeln(line);
    if (writeToStdout) stdout.writeln(line);
  }

  void info(String message) => writeln('[INFO] $message');
  void comment(String message) => writeln(message);
  void warn(String message) => writeln('[WARN] $message');
  void error(String message) => writeln('[ERROR] $message');
  void line(String message) => writeln(message);

  String fetch() => _buffer.toString();
  void clear() => _buffer.clear();
}

/// Base Artisan Command (`Illuminate\Console\Command`).
abstract class Command {
  String get signature;
  String get description => '';

  String get name => signature.split(RegExp(r'\s+')).first;

  late CommandOutput output;
  late ArgResults _parsedArgs;
  dynamic app;

  ArgParser buildParser() {
    final parser = ArgParser(allowTrailingOptions: true);
    for (final token in signature.split(RegExp(r'\s+')).skip(1)) {
      if (token.startsWith('{--') && token.endsWith('}')) {
        final inner = token.substring(3, token.length - 1);
        if (inner.endsWith('=')) {
          parser.addOption(inner.substring(0, inner.length - 1));
        } else {
          parser.addFlag(inner, negatable: false);
        }
      }
    }
    return parser;
  }

  List<String> get _positionalNames {
    final names = <String>[];
    for (final token in signature.split(RegExp(r'\s+')).skip(1)) {
      if (token.startsWith('{') &&
          !token.startsWith('{--') &&
          token.endsWith('}')) {
        var name = token.substring(1, token.length - 1);
        if (name.endsWith('?')) name = name.substring(0, name.length - 1);
        names.add(name);
      }
    }
    return names;
  }

  String? argument(String name) {
    final idx = _positionalNames.indexOf(name);
    if (idx == -1 || idx >= _parsedArgs.rest.length) return null;
    return _parsedArgs.rest[idx];
  }

  dynamic option(String name) =>
      _parsedArgs.options.contains(name) ? _parsedArgs[name] : null;

  void info(String msg) => output.info(msg);
  void comment(String msg) => output.comment(msg);
  void warn(String msg) => output.warn(msg);
  void error(String msg) => output.error(msg);
  void line(String msg) => output.line(msg);

  FutureOr<int> handle();

  Future<int> run(List<String> args, CommandOutput out, dynamic application) async {
    output = out;
    app = application;
    final parser = buildParser();
    _parsedArgs = parser.parse(args);
    return await handle();
  }
}

/// Closure-based Artisan command (`Artisan::command(...)`).
class ClosureCommand extends Command {
  @override
  final String signature;
  String _purpose = '';
  final FutureOr<dynamic> Function(ClosureCommand cmd) callback;

  ClosureCommand(this.signature, this.callback);

  @override
  String get description => _purpose;

  ClosureCommand purpose(String text) {
    _purpose = text;
    return this;
  }

  @override
  Future<int> handle() async {
    final res = await callback(this);
    return res is int ? res : 0;
  }
}

/// Scheduled task entry (`Illuminate\Console\Scheduling\Event`).
class ScheduledEvent {
  final FutureOr<void> Function() task;
  String expression = '* * * * *';
  String? descriptionText;

  ScheduledEvent(this.task);

  ScheduledEvent everyMinute() {
    expression = '* * * * *';
    return this;
  }

  ScheduledEvent hourly() {
    expression = '0 * * * *';
    return this;
  }

  ScheduledEvent daily() {
    expression = '0 0 * * *';
    return this;
  }

  ScheduledEvent cron(String expr) {
    expression = expr;
    return this;
  }

  ScheduledEvent name(String text) {
    descriptionText = text;
    return this;
  }
}

/// Task Scheduler (`Illuminate\Console\Scheduling\Schedule`).
class Schedule {
  final List<ScheduledEvent> events = [];

  ScheduledEvent call(FutureOr<void> Function() callback) {
    final evt = ScheduledEvent(callback);
    events.add(evt);
    return evt;
  }

  ScheduledEvent command(String commandName, ConsoleApplication artisan) {
    return call(() => artisan.call(commandName));
  }
}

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
