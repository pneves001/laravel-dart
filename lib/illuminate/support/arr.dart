part of 'support.dart';

/// Array/Map dot-notation helpers matching `Illuminate\Support\Arr`.
class Arr {
  Arr._();

  static bool exists(Map<String, dynamic> map, String key) => map.containsKey(key);

  static dynamic get(Map<String, dynamic> map, String? key, [dynamic defaultValue]) {
    if (key == null) return map;
    if (map.containsKey(key)) return map[key];
    if (!key.contains('.')) return defaultValue;

    dynamic current = map;
    for (final segment in key.split('.')) {
      if (current is Map && current.containsKey(segment)) {
        current = current[segment];
      } else {
        return value(defaultValue);
      }
    }
    return current;
  }

  static void set(Map<String, dynamic> map, String key, dynamic val) {
    final keys = key.split('.');
    Map<String, dynamic> current = map;
    for (var i = 0; i < keys.length - 1; i++) {
      final k = keys[i];
      if (current[k] is! Map<String, dynamic>) {
        current[k] = <String, dynamic>{};
      }
      current = current[k] as Map<String, dynamic>;
    }
    current[keys.last] = val;
  }

  static bool has(Map<String, dynamic> map, String key) {
    if (map.containsKey(key)) return true;
    dynamic current = map;
    for (final segment in key.split('.')) {
      if (current is Map && current.containsKey(segment)) {
        current = current[segment];
      } else {
        return false;
      }
    }
    return true;
  }

  static void forget(Map<String, dynamic> map, String key) {
    if (map.containsKey(key)) {
      map.remove(key);
      return;
    }
    final parts = key.split('.');
    dynamic current = map;
    for (var i = 0; i < parts.length - 1; i++) {
      if (current is Map && current.containsKey(parts[i])) {
        current = current[parts[i]];
      } else {
        return;
      }
    }
    if (current is Map) {
      current.remove(parts.last);
    }
  }

  static Map<String, dynamic> only(Map<String, dynamic> map, Iterable<String> keys) {
    final out = <String, dynamic>{};
    for (final key in keys) {
      if (map.containsKey(key)) out[key] = map[key];
    }
    return out;
  }

  static Map<String, dynamic> except(Map<String, dynamic> map, Iterable<String> keys) {
    final excluded = keys.toSet();
    return Map.fromEntries(map.entries.where((e) => !excluded.contains(e.key)));
  }

  static Map<String, dynamic> dot(Map<String, dynamic> map, [String prepend = '']) {
    final result = <String, dynamic>{};
    for (final entry in map.entries) {
      final key = prepend.isEmpty ? entry.key : '$prepend.${entry.key}';
      if (entry.value is Map<String, dynamic> && (entry.value as Map).isNotEmpty) {
        result.addAll(dot(entry.value as Map<String, dynamic>, key));
      } else {
        result[key] = entry.value;
      }
    }
    return result;
  }

  static List<dynamic> flatten(Iterable<dynamic> list, [int depth = 1 << 30]) {
    final result = <dynamic>[];
    for (final item in list) {
      if (item is Iterable && depth > 0) {
        result.addAll(flatten(item, depth - 1));
      } else {
        result.add(item);
      }
    }
    return result;
  }

  static List<T> wrap<T>(dynamic val) {
    if (val == null) return <T>[];
    if (val is List<T>) return val;
    if (val is Iterable) return val.cast<T>().toList();
    return <T>[val as T];
  }
}
