part of 'cache.dart';

/// Cache Manager (`Illuminate\Cache\CacheManager`).
class CacheManager {
  final Map<String, CacheRepository> _stores = {};
  String _defaultStore;

  CacheManager({
    String defaultStore = 'array',
    Map<String, CacheRepository>? stores,
  }) : _defaultStore = defaultStore {
    _stores['array'] = CacheRepository(ArrayCacheStore());
    if (stores != null) _stores.addAll(stores);
  }

  void addStore(String name, CacheStoreContract store) =>
      _stores[name] = CacheRepository(store);

  void setDefaultStore(String name) => _defaultStore = name;

  CacheRepository store([String? name]) {
    final key = name ?? _defaultStore;
    return _stores[key] ??
        (throw StateError('Cache store [$key] is not defined.'));
  }

  CacheLock lock(String name, [int seconds = 0, String? owner]) =>
      CacheLock(store().store, name, seconds, owner);

  FutureOr<T?> get<T>(String key, [T? defaultValue]) =>
      store().get<T>(key, defaultValue);

  FutureOr<bool> put(String key, dynamic value, [Duration? ttl]) =>
      store().put(key, value, ttl);

  FutureOr<bool> has(String key) => store().has(key);

  FutureOr<bool> forget(String key) => store().forget(key);

  FutureOr<T> remember<T>(
          String key, Duration ttl, FutureOr<T> Function() callback) =>
      store().remember<T>(key, ttl, callback);
}
