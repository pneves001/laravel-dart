part of 'console.dart';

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
