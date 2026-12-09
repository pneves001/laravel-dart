/// Illuminate\Redis ported to Dart (InMemory + TCP RESP Redis via `package:redis`).
library;

import 'dart:async';

import 'package:redis/redis.dart' as resp;

part 'connections/memory_connection.dart';
part 'connections/tcp_connection.dart';
part 'redis_manager.dart';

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
