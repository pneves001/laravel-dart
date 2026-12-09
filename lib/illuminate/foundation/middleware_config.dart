part of 'foundation.dart';

/// Middleware configuration passed to `withMiddleware(...)`.
class MiddlewareConfig {
  final List<dynamic> globalMiddleware = [];
  final Map<String, dynamic> aliases = {};

  void append(dynamic mw) => globalMiddleware.add(mw);
  void prepend(dynamic mw) => globalMiddleware.insert(0, mw);
  void alias(Map<String, dynamic> map) => aliases.addAll(map);
}
