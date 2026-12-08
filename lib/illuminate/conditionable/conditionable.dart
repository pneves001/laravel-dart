/// Illuminate\Conditionable ported to Dart.
library;

/// Provides fluent conditional execution (`when` and `unless`) on any class.
mixin Conditionable<Self> {
  /// Apply [callback] if [value] is truthy, or [defaultCallback] otherwise.
  R when<R>(
    dynamic value,
    R Function(Self self, dynamic value) callback, [
    R Function(Self self, dynamic value)? defaultCallback,
  ]) {
    final resolved = value is Function ? value(this) : value;
    final truthy = _isTruthy(resolved);
    if (truthy) {
      return callback(this as Self, resolved);
    }
    if (defaultCallback != null) {
      return defaultCallback(this as Self, resolved);
    }
    return this as R;
  }

  /// Apply [callback] unless [value] is truthy, or [defaultCallback] otherwise.
  R unless<R>(
    dynamic value,
    R Function(Self self, dynamic value) callback, [
    R Function(Self self, dynamic value)? defaultCallback,
  ]) {
    final resolved = value is Function ? value(this) : value;
    final truthy = _isTruthy(resolved);
    if (!truthy) {
      return callback(this as Self, resolved);
    }
    if (defaultCallback != null) {
      return defaultCallback(this as Self, resolved);
    }
    return this as R;
  }

  static bool _isTruthy(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value.isNotEmpty && value != '0';
    if (value is Iterable) return value.isNotEmpty;
    if (value is Map) return value.isNotEmpty;
    return true;
  }
}
