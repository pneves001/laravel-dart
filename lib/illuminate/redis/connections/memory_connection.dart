part of '../redis.dart';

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
