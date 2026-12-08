/// Illuminate\Redis ported to Dart (InMemory + TCP RESP Redis via `package:redis`).
library;

import 'dart:async';

import 'package:redis/redis.dart' as resp;

/// Redis connection contract (`Illuminate\Redis\Connections\Connection`).
abstract class RedisConnection {
  FutureOr<String?> get(String key);
  FutureOr<void> set(String key, String value, [int? ttlSeconds]);
  FutureOr<int> del(String key);
  FutureOr<bool> exists(String key);
  FutureOr<int> incr(String key, [int by = 1]);
  FutureOr<int> decr(String key, [int by = 1]);
  FutureOr<void> flushdb();
  FutureOr<void> close() {}
}

/// In-memory Redis connection for local testing and driver fallback.
class InMemoryRedisConnection implements RedisConnection {
  final Map<String, ({String value, int? expiresAt})> _store = {};

  int _now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  @override
  String? get(String key) {
    final entry = _store[key];
    if (entry == null) return null;
    if (entry.expiresAt != null && entry.expiresAt! <= _now()) {
      _store.remove(key);
      return null;
    }
    return entry.value;
  }

  @override
  void set(String key, String value, [int? ttlSeconds]) {
    final exp = ttlSeconds == null ? null : _now() + ttlSeconds;
    _store[key] = (value: value, expiresAt: exp);
  }

  @override
  int del(String key) => _store.remove(key) != null ? 1 : 0;

  @override
  bool exists(String key) => get(key) != null;

  @override
  int incr(String key, [int by = 1]) {
    final current = int.tryParse(get(key) ?? '0') ?? 0;
    final next = current + by;
    set(key, next.toString());
    return next;
  }

  @override
  int decr(String key, [int by = 1]) => incr(key, -by);

  @override
  void flushdb() => _store.clear();

  @override
  void close() => _store.clear();
}

/// Real TCP Redis connection backed by `package:redis`.
class TcpRedisConnection implements RedisConnection {
  final String host;
  final int port;
  final String? password;
  final int database;
  final resp.RedisConnection _client = resp.RedisConnection();
  resp.Command? _cmd;

  TcpRedisConnection({
    this.host = '127.0.0.1',
    this.port = 6379,
    this.password,
    this.database = 0,
  });

  Future<resp.Command> _command() async {
    if (_cmd != null) return _cmd!;
    final cmd = await _client.connect(host, port);
    if (password != null && password!.isNotEmpty) {
      await cmd.send_object(['AUTH', password!]);
    }
    if (database != 0) {
      await cmd.send_object(['SELECT', database]);
    }
    _cmd = cmd;
    return cmd;
  }

  @override
  Future<String?> get(String key) async {
    final cmd = await _command();
    final res = await cmd.send_object(['GET', key]);
    return res?.toString();
  }

  @override
  Future<void> set(String key, String value, [int? ttlSeconds]) async {
    final cmd = await _command();
    if (ttlSeconds != null) {
      await cmd.send_object(['SETEX', key, ttlSeconds, value]);
    } else {
      await cmd.send_object(['SET', key, value]);
    }
  }

  @override
  Future<int> del(String key) async {
    final cmd = await _command();
    final res = await cmd.send_object(['DEL', key]);
    return (res as num?)?.toInt() ?? 0;
  }

  @override
  Future<bool> exists(String key) async {
    final cmd = await _command();
    final res = await cmd.send_object(['EXISTS', key]);
    return ((res as num?)?.toInt() ?? 0) > 0;
  }

  @override
  Future<int> incr(String key, [int by = 1]) async {
    final cmd = await _command();
    final res = await cmd.send_object(['INCRBY', key, by]);
    return (res as num).toInt();
  }

  @override
  Future<int> decr(String key, [int by = 1]) => incr(key, -by);

  @override
  Future<void> flushdb() async {
    final cmd = await _command();
    await cmd.send_object(['FLUSHDB']);
  }

  @override
  Future<void> close() async {
    if (_cmd != null) {
      await _client.close();
      _cmd = null;
    }
  }
}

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
