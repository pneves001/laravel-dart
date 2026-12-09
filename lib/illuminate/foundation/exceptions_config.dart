part of 'foundation.dart';

/// Exception handling configuration passed to `withExceptions(...)`.
class ExceptionsConfig {
  bool Function(Request request)? jsonWhen;
  final List<void Function(Object error, StackTrace stack)> _reportCallbacks = [];

  void shouldRenderJsonWhen(bool Function(Request request) predicate) {
    jsonWhen = predicate;
  }

  void reportable(void Function(Object error, StackTrace stack) callback) {
    _reportCallbacks.add(callback);
  }

  void report(Object error, StackTrace stack) {
    for (final cb in _reportCallbacks) {
      cb(error, stack);
    }
  }
}
