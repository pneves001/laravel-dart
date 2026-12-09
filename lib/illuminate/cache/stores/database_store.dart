part of '../cache.dart';

/// Database-backed cache store matching Laravel's `cache` and `cache_locks` tables.
class DatabaseCacheStore implements CacheStoreContract {
  final DatabaseConnection connection;
  final String table;
  final String lockTable;
  final String prefix;

  DatabaseCacheStore(
    this.connection, {
    this.table = 'cache',
    this.lockTable = 'cache_locks',
    this.prefix = '',
  });

  int _nowSeconds() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  @override
  Future<T?> get<T>(String key) async {
    final fullKey = '$prefix$key';
    final row = await connection.table(table).where('key', fullKey).firstAsync();
    if (row == null) return null;
    final expiration = (row['expiration'] as num).toInt();
    if (expiration <= _nowSeconds()) {
      await forget(key);
      return null;
    }
    return jsonDecode(row['value'] as String) as T?;
  }

  @override
  Future<Map<String, dynamic>> many(List<String> keys) async {
    final out = <String, dynamic>{};
    for (final k in keys) {
      out[k] = await get<dynamic>(k);
    }
    return out;
  }

  @override
  Future<bool> put(String key, dynamic value, int seconds) async {
    final fullKey = '$prefix$key';
    final expiration = _nowSeconds() + (seconds <= 0 ? 315360000 : seconds);
    final encoded = jsonEncode(value);
    final existing =
        await connection.table(table).where('key', fullKey).firstAsync();
    if (existing == null) {
      await connection.table(table).insertAsync({
        'key': fullKey,
        'value': encoded,
        'expiration': expiration,
      });
    } else {
      await connection.table(table).where('key', fullKey).updateAsync({
        'value': encoded,
        'expiration': expiration,
      });
    }
    return true;
  }

  @override
  Future<bool> putMany(Map<String, dynamic> values, int seconds) async {
    for (final e in values.entries) {
      await put(e.key, e.value, seconds);
    }
    return true;
  }

  @override
  Future<int?> increment(String key, [int value = 1]) async {
    final next = (await get<int>(key) ?? 0) + value;
    await put(key, next, 3600);
    return next;
  }

  @override
  Future<int?> decrement(String key, [int value = 1]) => increment(key, -value);

  @override
  Future<bool> forever(String key, dynamic value) => put(key, value, 315360000);

  @override
  Future<bool> forget(String key) async {
    await connection.table(table).where('key', '$prefix$key').deleteAsync();
    return true;
  }

  @override
  Future<bool> flush() async {
    await connection.table(table).truncateAsync();
    return true;
  }

  @override
  String getPrefix() => prefix;

  /// Acquire an atomic cache lock in `cache_locks`.
  Future<bool> acquireLock(String name, String owner, int seconds) async {
    final now = _nowSeconds();
    final existing =
        await connection.table(lockTable).where('key', name).firstAsync();
    if (existing != null) {
      final exp = (existing['expiration'] as num).toInt();
      if (exp > now) return false;
      await connection.table(lockTable).where('key', name).updateAsync({
        'owner': owner,
        'expiration': now + seconds,
      });
      return true;
    }
    await connection.table(lockTable).insertAsync({
      'key': name,
      'owner': owner,
      'expiration': now + seconds,
    });
    return true;
  }

  Future<bool> releaseLock(String name, String owner) async {
    final deleted = await connection
        .table(lockTable)
        .where('key', name)
        .where('owner', owner)
        .deleteAsync();
    return deleted > 0;
  }
}
