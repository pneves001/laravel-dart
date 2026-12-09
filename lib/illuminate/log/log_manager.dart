part of 'log.dart';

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
