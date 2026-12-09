part of '../cache.dart';

/// In-memory cache store (`array` driver).
class ArrayCacheStore implements CacheStoreContract {
  final Map<String, ({dynamic value, int? expiresAt})> _storage = {};
  final String prefix;

  ArrayCacheStore({this.prefix = ''});

  int _nowSeconds() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  @override
  FutureOr<T?> get<T>(String key) {
    final entry = _storage[key];
    if (entry == null) return null;
    if (entry.expiresAt != null && entry.expiresAt! <= _nowSeconds()) {
      _storage.remove(key);
      return null;
    }
    return entry.value as T?;
  }

  @override
  FutureOr<Map<String, dynamic>> many(List<String> keys) async {
    final result = <String, dynamic>{};
    for (final k in keys) {
      result[k] = await get<dynamic>(k);
    }
    return result;
  }

  @override
  FutureOr<bool> put(String key, dynamic value, int seconds) {
    final expires = seconds <= 0 ? null : _nowSeconds() + seconds;
    _storage[key] = (value: value, expiresAt: expires);
    return true;
  }

  @override
  FutureOr<bool> putMany(Map<String, dynamic> values, int seconds) async {
    for (final e in values.entries) {
      await put(e.key, e.value, seconds);
    }
    return true;
  }

  @override
  FutureOr<int?> increment(String key, [int value = 1]) async {
    final current = await get<int>(key) ?? 0;
    final next = current + value;
    final existingExp = _storage[key]?.expiresAt;
    _storage[key] = (value: next, expiresAt: existingExp);
    return next;
  }

  @override
  FutureOr<int?> decrement(String key, [int value = 1]) =>
      increment(key, -value);

  @override
  FutureOr<bool> forever(String key, dynamic value) {
    _storage[key] = (value: value, expiresAt: null);
    return true;
  }

  @override
  FutureOr<bool> forget(String key) {
    _storage.remove(key);
    return true;
  }

  @override
  FutureOr<bool> flush() {
    _storage.clear();
    return true;
  }

  @override
  String getPrefix() => prefix;
}
