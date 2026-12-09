part of '../session.dart';

/// Middleware that verifies CSRF tokens on state-changing requests.
class VerifyCsrfToken implements HttpMiddleware {
  final Set<String> except;
  VerifyCsrfToken({this.except = const {}});

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) {
    if (request is! Request) return next(request);
    const readingMethods = {'GET', 'HEAD', 'OPTIONS'};
    if (readingMethods.contains(request.method)) {
      return next(request);
    }
    if (except.any((p) => request.isPath(p))) {
      return next(request);
    }

    final session = request.session;
    if (session is! SessionStore) {
      throw HttpException(419, 'CSRF session unavailable.');
    }
    final sessionToken = session.token();
    final reqToken =
        request.input('_token')?.toString() ?? request.header('x-csrf-token');
    if (reqToken == null || !_constantTimeEquals(reqToken, sessionToken)) {
      throw HttpException(419, 'CSRF token mismatch.');
    }
    return next(request);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
