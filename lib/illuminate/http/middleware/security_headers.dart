part of '../http.dart';

/// Built-in middleware: SecurityHeadersMiddleware.
class SecurityHeadersMiddleware implements HttpMiddleware {
  final String frameOptions;
  final String referrerPolicy;

  SecurityHeadersMiddleware({
    this.frameOptions = 'SAMEORIGIN',
    this.referrerPolicy = 'strict-origin-when-cross-origin',
  });

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) async {
    final response = await next(request);
    if (response is Response) {
      response.headers.putIfAbsent('x-content-type-options', () => 'nosniff');
      response.headers.putIfAbsent('x-frame-options', () => frameOptions);
      response.headers.putIfAbsent('referrer-policy', () => referrerPolicy);
      response.headers.putIfAbsent('x-xss-protection', () => '0');
    }
    return response;
  }
}
