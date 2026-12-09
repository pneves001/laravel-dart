part of '../http.dart';

/// Built-in middleware: TrimStrings.
class TrimStrings implements HttpMiddleware {
  final Set<String> except;
  TrimStrings({this.except = const {'password', 'password_confirmation', 'current_password'}});

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) {
    if (request is Request) {
      for (final key in request.body.keys.toList()) {
        if (!except.contains(key) && request.body[key] is String) {
          request.body[key] = (request.body[key] as String).trim();
        }
      }
    }
    return next(request);
  }
}
