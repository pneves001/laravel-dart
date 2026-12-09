part of 'cache.dart';

/// Cache Repository (`Illuminate\Cache\Repository`).
class CacheRepository implements CacheRepositoryContract {
  final CacheStoreContract store;
  int defaultTtlSeconds;

  CacheRepository(this.store, {this.defaultTtlSeconds = 3600});

  @override
  FutureOr<bool> has(String key) async => (await store.get<dynamic>(key)) != null;

  @override
  FutureOr<T?> get<T>(String key, [T? defaultValue]) async {
    final val = await store.get<T>(key);
    return val ?? (defaultValue is Function ? defaultValue() as T? : defaultValue);
  }

  @override
  FutureOr<T> remember<T>(
    String key,
    Duration ttl,
    FutureOr<T> Function() callback,
  ) async {
    final cached = await store.get<T>(key);
    if (cached != null) return cached;
    final fresh = await callback();
    await put(key, fresh, ttl);
    return fresh;
  }

  @override
  FutureOr<T> rememberForever<T>(
    String key,
    FutureOr<T> Function() callback,
  ) async {
    final cached = await store.get<T>(key);
    if (cached != null) return cached;
    final fresh = await callback();
    await forever(key, fresh);
    return fresh;
  }

  @override
  FutureOr<bool> put(String key, dynamic value, [Duration? ttl]) =>
      store.put(key, value, ttl?.inSeconds ?? defaultTtlSeconds);

  @override
  FutureOr<bool> add(String key, dynamic value, [Duration? ttl]) async {
    if (await has(key)) return false;
    return put(key, value, ttl);
  }

  @override
  FutureOr<bool> forever(String key, dynamic value) => store.forever(key, value);

  @override
  FutureOr<bool> forget(String key) => store.forget(key);

  FutureOr<T?> pull<T>(String key, [T? defaultValue]) async {
    final val = await get<T>(key, defaultValue);
    await forget(key);
    return val;
  }

  @override
  FutureOr<bool> clear() => store.flush();
}
