/// Illuminate\Log ported to Dart.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

/// PSR-3 / Monolog severity levels.
enum LogLevel {
  emergency(0),
  alert(1),
  critical(2),
  error(3),
  warning(4),
  notice(5),
  info(6),
  debug(7);

  final int priority;
  const LogLevel(this.priority);

  static LogLevel parse(String name) {
    return LogLevel.values.firstWhere(
      (l) => l.name == name.toLowerCase(),
      orElse: () => LogLevel.debug,
    );
  }
}

/// Base logger contract matching `Psr\Log\LoggerInterface`.
abstract class Logger {
  void log(LogLevel level, String message, [Map<String, dynamic> context = const {}]);

  void emergency(String message, [Map<String, dynamic> context = const {}]) =>
      log(LogLevel.emergency, message, context);
  void alert(String message, [Map<String, dynamic> context = const {}]) =>
      log(LogLevel.alert, message, context);
  void critical(String message, [Map<String, dynamic> context = const {}]) =>
      log(LogLevel.critical, message, context);
  void error(String message, [Map<String, dynamic> context = const {}]) =>
      log(LogLevel.error, message, context);
  void warning(String message, [Map<String, dynamic> context = const {}]) =>
      log(LogLevel.warning, message, context);
  void notice(String message, [Map<String, dynamic> context = const {}]) =>
      log(LogLevel.notice, message, context);
  void info(String message, [Map<String, dynamic> context = const {}]) =>
      log(LogLevel.info, message, context);
  void debug(String message, [Map<String, dynamic> context = const {}]) =>
      log(LogLevel.debug, message, context);
}

String _formatLogLine(LogLevel level, String message, Map<String, dynamic> context) {
  final ts = DateTime.now().toIso8601String();
  final ctx = context.isEmpty ? '' : ' $context';
  return '[$ts] local.${level.name.toUpperCase()}: $message$ctx';
}

/// Writes logs to a single file (`single` driver).
class SingleFileLogger extends Logger {
  final String path;
  final LogLevel minLevel;

  SingleFileLogger(this.path, {this.minLevel = LogLevel.debug});

  @override
  void log(LogLevel level, String message, [Map<String, dynamic> context = const {}]) {
    if (level.priority > minLevel.priority) return;
    final file = File(path);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('${_formatLogLine(level, message, context)}\n',
        mode: FileMode.append);
  }
}

/// Writes logs to a daily rotating file (`daily` driver).
class DailyFileLogger extends Logger {
  final String directory;
  final LogLevel minLevel;

  DailyFileLogger(this.directory, {this.minLevel = LogLevel.debug});

  @override
  void log(LogLevel level, String message, [Map<String, dynamic> context = const {}]) {
    if (level.priority > minLevel.priority) return;
    final now = DateTime.now();
    final date =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final file = File(p.join(directory, 'laravel-$date.log'));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('${_formatLogLine(level, message, context)}\n',
        mode: FileMode.append);
  }
}

/// Writes logs to stderr (`stderr` driver).
class StderrLogger extends Logger {
  final LogLevel minLevel;
  StderrLogger({this.minLevel = LogLevel.debug});

  @override
  void log(LogLevel level, String message, [Map<String, dynamic> context = const {}]) {
    if (level.priority > minLevel.priority) return;
    stderr.writeln(_formatLogLine(level, message, context));
  }
}

/// Discards all log entries (`null` driver).
class NullLogger extends Logger {
  @override
  void log(LogLevel level, String message, [Map<String, dynamic> context = const {}]) {}
}

/// In-memory logger useful for tests.
class MemoryLogger extends Logger {
  final List<({LogLevel level, String message, Map<String, dynamic> context})> entries = [];

  @override
  void log(LogLevel level, String message, [Map<String, dynamic> context = const {}]) {
    entries.add((level: level, message: message, context: Map.from(context)));
  }
}

/// Fans log entries out to multiple channels (`stack` driver).
class StackLogger extends Logger {
  final List<Logger> channels;
  StackLogger(this.channels);

  @override
  void log(LogLevel level, String message, [Map<String, dynamic> context = const {}]) {
    for (final channel in channels) {
      channel.log(level, message, context);
    }
  }
}

/// Log manager matching `Illuminate\Log\LogManager`.
class LogManager extends Logger {
  final Map<String, Logger> _channels = {};
  String _defaultChannel;

  LogManager({
    String defaultChannel = 'stack',
    Map<String, Logger>? channels,
  }) : _defaultChannel = defaultChannel {
    if (channels != null) _channels.addAll(channels);
    _channels.putIfAbsent('null', () => NullLogger());
    _channels.putIfAbsent('stderr', () => StderrLogger());
  }

  void addChannel(String name, Logger logger) => _channels[name] = logger;

  void setDefaultChannel(String name) => _defaultChannel = name;

  Logger channel([String? name]) {
    final key = name ?? _defaultChannel;
    return _channels[key] ?? _channels['null']!;
  }

  Logger stack(List<String> names) =>
      StackLogger(names.map((n) => channel(n)).toList());

  @override
  void log(LogLevel level, String message, [Map<String, dynamic> context = const {}]) {
    channel().log(level, message, context);
  }
}
