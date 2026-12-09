part of 'redis.dart';

/// Redis Manager (`Illuminate\Redis\RedisManager`).
class RedisManager {
  final Map<String, RedisConnection> _connections = {
    'default': InMemoryRedisConnection(),
  };

  void addConnection(String name, RedisConnection conn) =>
      _connections[name] = conn;

  RedisConnection connection([String name = 'default']) =>
      _connections[name] ??
      (throw StateError('Redis connection [$name] is not configured.'));
}
