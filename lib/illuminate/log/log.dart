/// Illuminate\Log ported to Dart.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

part 'logger_channels.dart';
part 'log_manager.dart';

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
