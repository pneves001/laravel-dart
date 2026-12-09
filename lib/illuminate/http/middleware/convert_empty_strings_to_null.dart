part of '../http.dart';

/// Built-in middleware: ConvertEmptyStringsToNull.
class ConvertEmptyStringsToNull implements HttpMiddleware {
  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) {
    if (request is Request) {
      for (final key in request.body.keys.toList()) {
        if (request.body[key] == '') {
          request.body[key] = null;
        }
      }
    }
    return next(request);
  }
}
