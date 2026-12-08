/// Illuminate\Config ported to Dart.
library;

import '../contracts/contracts.dart';
import '../support/support.dart';

/// Configuration repository supporting dot-notation access (`config('app.name')`).
class ConfigRepository implements ConfigRepositoryContract {
  final Map<String, dynamic> _items;

  ConfigRepository([Map<String, dynamic>? items])
      : _items = items != null ? _deepCopyMap(items) : <String, dynamic>{};

  static Map<String, dynamic> _deepCopyMap(Map<String, dynamic> source) {
    final copy = <String, dynamic>{};
    source.forEach((key, val) {
      if (val is Map<String, dynamic>) {
        copy[key] = _deepCopyMap(val);
      } else if (val is List) {
        copy[key] = List<dynamic>.from(val);
      } else {
        copy[key] = val;
      }
    });
    return copy;
  }

  @override
  bool has(String key) => Arr.has(_items, key);

  @override
  T? get<T>(String key, [T? defaultValue]) {
    final val = Arr.get(_items, key, defaultValue);
    if (val == null) return defaultValue;
    return val as T?;
  }

  dynamic getAny(String key, [dynamic defaultValue]) =>
      Arr.get(_items, key, defaultValue);

  @override
  void set(String key, dynamic val) => Arr.set(_items, key, val);

  void setMany(Map<String, dynamic> keys) {
    keys.forEach(set);
  }

  @override
  Map<String, dynamic> all() => _deepCopyMap(_items);

  @override
  void prepend(String key, dynamic val) {
    final existing = getAny(key);
    if (existing is List) {
      set(key, [val, ...existing]);
    } else {
      set(key, [val]);
    }
  }

  @override
  void push(String key, dynamic val) {
    final existing = getAny(key);
    if (existing is List) {
      set(key, [...existing, val]);
    } else {
      set(key, [val]);
    }
  }
}
