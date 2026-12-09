part of 'contracts.dart';

/// Cache store contract (Illuminate\Contracts\Cache\Store).
abstract class CacheStoreContract {
  FutureOr<T?> get<T>(String key);
  FutureOr<Map<String, dynamic>> many(List<String> keys);
  FutureOr<bool> put(String key, dynamic value, int seconds);
  FutureOr<bool> putMany(Map<String, dynamic> values, int seconds);
  FutureOr<int?> increment(String key, [int value = 1]);
  FutureOr<int?> decrement(String key, [int value = 1]);
  FutureOr<bool> forever(String key, dynamic value);
  FutureOr<bool> forget(String key);
  FutureOr<bool> flush();
  String getPrefix();
}

/// Cache repository contract (Illuminate\Contracts\Cache\Repository).
abstract class CacheRepositoryContract {
  FutureOr<bool> has(String key);
  FutureOr<T?> get<T>(String key, [T? defaultValue]);
  FutureOr<T> remember<T>(String key, Duration ttl, FutureOr<T> Function() callback);
  FutureOr<T> rememberForever<T>(String key, FutureOr<T> Function() callback);
  FutureOr<bool> put(String key, dynamic value, [Duration? ttl]);
  FutureOr<bool> add(String key, dynamic value, [Duration? ttl]);
  FutureOr<bool> forever(String key, dynamic value);
  FutureOr<bool> forget(String key);
  FutureOr<bool> clear();
}
