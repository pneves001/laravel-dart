part of 'http.dart';

/// ResponseFactory (`response()`).
class ResponseFactory {
  Response make([dynamic content = '', int status = 200, Map<String, String>? headers]) =>
      Response(content, status, headers);

  JsonResponse json(dynamic data, [int status = 200, Map<String, String>? headers]) =>
      JsonResponse(data, status, headers);

  Response noContent([int status = 204]) => Response('', status);

  RedirectResponse redirectTo(String path, [int status = 302]) =>
      RedirectResponse(path, status);
}
