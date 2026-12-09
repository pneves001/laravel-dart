part of 'http.dart';

/// JSON Response (`Illuminate\Http\JsonResponse`).
class JsonResponse extends Response {
  final dynamic data;

  JsonResponse(
    this.data, [
    int statusCode = 200,
    Map<String, String>? headers,
  ]) : super(
          jsonEncode(data),
          statusCode,
          {
            'content-type': 'application/json',
            if (headers != null) ...headers,
          },
        );
}
