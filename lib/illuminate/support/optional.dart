part of 'support.dart';

/// Null-safe optional wrapper matching `Illuminate\Support\Optional`.
class Optional<T> {
  final T? value;
  const Optional(this.value);

  R? call<R>(R Function(T val) fn) => value == null ? null : fn(value as T);
}
