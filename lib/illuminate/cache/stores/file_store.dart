part of '../cache.dart';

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
