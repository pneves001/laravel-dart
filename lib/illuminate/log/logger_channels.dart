part of 'log.dart';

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
