import '../../http/http.dart';
import 'helpers.dart';

class Http {
  Http._();
  static Future<HttpClientResponse> get(String url) => app().httpClient.get(url);
  static Future<HttpClientResponse> post(String url, [Map<String, dynamic>? data]) =>
      app().httpClient.post(url, data);
  static void fake(Map<String, HttpClientResponse> stubs) => app().httpClient.fake(stubs);
}
