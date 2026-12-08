/// Illuminate\Broadcasting ported to Dart.
library;

import 'dart:async';

import '../log/log.dart';

/// Broadcast Channel (`Illuminate\Broadcasting\Channel`).
class Channel {
  final String name;
  const Channel(this.name);
  @override
  String toString() => name;
}

class PrivateChannel extends Channel {
  const PrivateChannel(String name) : super('private-$name');
}

class PresenceChannel extends Channel {
  const PresenceChannel(String name) : super('presence-$name');
}

/// Broadcaster contract (`Illuminate\Contracts\Broadcasting\Broadcaster`).
abstract class Broadcaster {
  FutureOr<void> broadcast(
      List<Channel> channels, String event, Map<String, dynamic> payload);
}

class NullBroadcaster implements Broadcaster {
  @override
  void broadcast(List<Channel> channels, String event, Map<String, dynamic> payload) {}
}

class LogBroadcaster implements Broadcaster {
  final Logger logger;
  LogBroadcaster(this.logger);

  @override
  void broadcast(List<Channel> channels, String event, Map<String, dynamic> payload) {
    logger.info(
      'Broadcasting [$event] on channels [${channels.map((c) => c.name).join(', ')}]',
      payload,
    );
  }
}

/// Broadcast Manager (`Illuminate\Broadcasting\BroadcastManager`).
class BroadcastManager {
  final Map<String, Broadcaster> _drivers = {'null': NullBroadcaster()};
  final String _defaultDriver;

  BroadcastManager({String defaultDriver = 'null', Logger? logger})
      : _defaultDriver = defaultDriver {
    if (logger != null) {
      _drivers['log'] = LogBroadcaster(logger);
    }
  }

  void addDriver(String name, Broadcaster broadcaster) =>
      _drivers[name] = broadcaster;

  Broadcaster connection([String? name]) {
    final key = name ?? _defaultDriver;
    return _drivers[key] ?? _drivers['null']!;
  }

  FutureOr<void> broadcast(
      List<Channel> channels, String event, Map<String, dynamic> payload) =>
      connection().broadcast(channels, event, payload);
}
