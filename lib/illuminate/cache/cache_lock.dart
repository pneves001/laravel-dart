part of 'cache.dart';

/// Cache Lock (`Illuminate\Cache\Lock`).
class CacheLock {
  final String name;
  final int seconds;
  final String owner;
  final CacheStoreContract store;

  CacheLock(this.store, this.name, this.seconds, [String? owner])
      : owner = owner ?? Str.random(16);

  FutureOr<bool> acquire() async {
    if (store is DatabaseCacheStore) {
      return (store as DatabaseCacheStore).acquireLock(name, owner, seconds);
    }
    final existing = await store.get<String>('lock:$name');
    if (existing != null) return false;
    return store.put('lock:$name', owner, seconds);
  }

  FutureOr<bool> release() async {
    if (store is DatabaseCacheStore) {
      return (store as DatabaseCacheStore).releaseLock(name, owner);
    }
    final existing = await store.get<String>('lock:$name');
    if (existing == owner) {
      return store.forget('lock:$name');
    }
    return false;
  }
}
