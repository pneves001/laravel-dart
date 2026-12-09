import '../../cache/cache.dart';
import 'helpers.dart';

class Cache {
  Cache._();
  static CacheRepository store([String? name]) => app().cache.store(name);
  static Future<T?> get<T>(String key, [T? defaultValue]) async =>
      await app().cache.get<T>(key, defaultValue);
  static Future<bool> put(String key, dynamic value, [Duration? ttl]) async =>
      await app().cache.put(key, value, ttl);
  static Future<bool> has(String key) async => await app().cache.has(key);
  static Future<bool> forget(String key) async => await app().cache.forget(key);
  static CacheLock lock(String name, [int seconds = 0, String? owner]) =>
      app().cache.lock(name, seconds, owner);
}
