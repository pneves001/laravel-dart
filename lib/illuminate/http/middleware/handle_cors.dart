part of '../http.dart';

/// Built-in middleware: HandleCors.
class HandleCors implements HttpMiddleware {
  final String allowOrigin;
  final String allowMethods;
  final String allowHeaders;

  HandleCors({
    this.allowOrigin = '*',
    this.allowMethods = 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    this.allowHeaders = 'Content-Type, Authorization, X-Requested-With, X-CSRF-TOKEN',
  });

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) async {
    if (request is Request && request.method == 'OPTIONS') {
      return Response('', 204, {
        'access-control-allow-origin': allowOrigin,
        'access-control-allow-methods': allowMethods,
        'access-control-allow-headers': allowHeaders,
      });
    }
    final response = await next(request);
    if (response is Response) {
      response.header('access-control-allow-origin', allowOrigin);
      response.header('access-control-allow-methods', allowMethods);
      response.header('access-control-allow-headers', allowHeaders);
    }
    return response;
  }
}
