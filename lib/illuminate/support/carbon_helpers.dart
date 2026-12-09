part of 'support.dart';

/// Helper functions matching Laravel's global support helpers.
T tap<T>(T value, void Function(T val) callback) {
  callback(value);
  return value;
}

dynamic value(dynamic val, [List<dynamic> args = const []]) {
  if (val is Function) {
    return Function.apply(val, args);
  }
  return val;
}

bool blank(dynamic val) {
  if (val == null) return true;
  if (val is String) return val.trim().isEmpty;
  if (val is Iterable) return val.isEmpty;
  if (val is Map) return val.isEmpty;
  return false;
}

bool filled(dynamic val) => !blank(val);

dynamic dataGet(dynamic target, String? key, [dynamic defaultValue]) {
  if (key == null) return target;
  if (target is Map<String, dynamic>) {
    return Arr.get(target, key, defaultValue);
  }
  return defaultValue;
}

void dataSet(Map<String, dynamic> target, String key, dynamic val) {
  Arr.set(target, key, val);
}
