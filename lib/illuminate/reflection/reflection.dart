/// Illuminate\Reflection ported to Dart.
library;

/// Lightweight runtime type and callable inspection helpers.
class Reflector {
  const Reflector._();

  /// Returns true if [value] is callable (a Function).
  static bool isCallable(Object? value) => value is Function;

  /// Returns the runtime type name of [value] or type [T].
  static String classBasename(Object target) {
    final name = target is Type ? target.toString() : target.runtimeType.toString();
    final genericIdx = name.indexOf('<');
    return genericIdx == -1 ? name : name.substring(0, genericIdx);
  }

  /// Safely invokes [callback] if it is a Function, otherwise returns [callback].
  static dynamic unwrap(dynamic value, [List<dynamic> args = const []]) {
    if (value is Function) {
      return Function.apply(value, args);
    }
    return value;
  }
}
