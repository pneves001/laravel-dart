/// Illuminate\Macroable ported to Dart.
library;

/// Provides dynamic runtime macro registration and invocation for classes.
mixin Macroable {
  static final Map<Type, Map<String, Function>> _macros = {};

  /// Register a custom macro on [type].
  static void registerMacro(Type type, String name, Function macro) {
    _macros.putIfAbsent(type, () => {})[name] = macro;
  }

  /// Checks if a macro is registered for [type].
  static bool hasMacroFor(Type type, String name) {
    return _macros[type]?.containsKey(name) ?? false;
  }

  /// Flush all macros for [type], or all types if omitted.
  static void flushMacros([Type? type]) {
    if (type == null) {
      _macros.clear();
    } else {
      _macros.remove(type);
    }
  }

  /// Register an instance macro for this runtimeType.
  void macro(String name, Function callback) {
    registerMacro(runtimeType, name, callback);
  }

  /// Check if a macro exists on this runtimeType.
  bool hasMacro(String name) => hasMacroFor(runtimeType, name);

  /// Invoke a registered macro on this runtimeType.
  dynamic callMacro(String name, [List<dynamic> positional = const [], Map<Symbol, dynamic> named = const {}]) {
    final fn = _macros[runtimeType]?[name];
    if (fn == null) {
      throw StateError('Method $runtimeType.$name does not exist.');
    }
    return Function.apply(fn, positional, named);
  }
}
