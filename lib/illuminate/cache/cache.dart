/// Illuminate\Cache ported to Dart (ArrayStore, FileStore, DatabaseStore, Repository, CacheManager, Lock).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../contracts/contracts.dart';
import '../database/database.dart';
import '../support/support.dart';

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

/// File-backed cache store (`file` driver).
class FileCacheStore implements CacheStoreContract {
  final String directory;
  final String prefix;

  FileCacheStore(this.directory, {this.prefix = ''});

  String _pathFor(String key) {
    final hash = sha1.convert(utf8.encode('$prefix$key')).toString();
    return p.join(directory, hash.substring(0, 2), hash.substring(2, 4), hash);
  }

  int _nowSeconds() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  @override
  T? get<T>(String key) {
    final file = File(_pathFor(key));
    if (!file.existsSync()) return null;
    try {
      final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final exp = decoded['expiration'] as int?;
      if (exp != null && exp <= _nowSeconds()) {
        file.deleteSync();
        return null;
      }
      return decoded['value'] as T?;
    } catch (_) {
      return null;
    }
  }

  @override
  Map<String, dynamic> many(List<String> keys) =>
      {for (final k in keys) k: get<dynamic>(k)};

  @override
  bool put(String key, dynamic value, int seconds) {
    final file = File(_pathFor(key));
    file.parent.createSync(recursive: true);
    final exp = seconds <= 0 ? 9999999999 : _nowSeconds() + seconds;
    file.writeAsStringSync(jsonEncode({'expiration': exp, 'value': value}));
    return true;
  }

  @override
  bool putMany(Map<String, dynamic> values, int seconds) {
    values.forEach((k, v) => put(k, v, seconds));
    return true;
  }

  @override
  int? increment(String key, [int value = 1]) {
    final next = (get<int>(key) ?? 0) + value;
    put(key, next, 3600);
    return next;
  }

  @override
  int? decrement(String key, [int value = 1]) => increment(key, -value);

  @override
  bool forever(String key, dynamic value) => put(key, value, 315360000);

  @override
  bool forget(String key) {
    final file = File(_pathFor(key));
    if (file.existsSync()) file.deleteSync();
    return true;
  }

  @override
  bool flush() {
    final dir = Directory(directory);
    if (dir.existsSync()) {
      for (final entity in dir.listSync()) {
        entity.deleteSync(recursive: true);
      }
    }
    return true;
  }

  @override
  String getPrefix() => prefix;
}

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
