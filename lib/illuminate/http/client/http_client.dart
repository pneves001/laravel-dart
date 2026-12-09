part of '../http.dart';

/// HTTP Client response wrapper matching `Illuminate\Http\Client\Response`.
class HttpClientResponse {
  final int statusCode;
  final String body;
  final Map<String, String> headers;

  HttpClientResponse({
    required this.statusCode,
    required this.body,
    this.headers = const {},
  });

  bool get successful => statusCode >= 200 && statusCode < 300;
  bool get ok => statusCode == 200;
  bool get failed => statusCode >= 400;

  dynamic json([String? key]) {
    final decoded = jsonDecode(body);
    if (key == null) return decoded;
    if (decoded is Map<String, dynamic>) return Arr.get(decoded, key);
    return null;
  }
}

/// Outgoing HTTP Client (`Illuminate\Support\Facades\Http` / `PendingRequest`).
class PendingHttpRequest {
  final Map<String, String> _headers = {};
  final HttpClientManager? _manager;

  PendingHttpRequest([this._manager]);

  PendingHttpRequest withHeaders(Map<String, String> headers) {
    _headers.addAll(headers);
    return this;
  }

  PendingHttpRequest withToken(String token) {
    _headers['Authorization'] = 'Bearer $token';
    return this;
  }

  PendingHttpRequest acceptJson() {
    _headers['Accept'] = 'application/json';
    return this;
  }

  Future<HttpClientResponse> get(String url) => send('GET', url);

  Future<HttpClientResponse> post(String url, [Map<String, dynamic>? data]) =>
      send('POST', url, data);

  Future<HttpClientResponse> put(String url, [Map<String, dynamic>? data]) =>
      send('PUT', url, data);

  Future<HttpClientResponse> delete(String url, [Map<String, dynamic>? data]) =>
      send('DELETE', url, data);

  Future<HttpClientResponse> send(
    String method,
    String url, [
    Map<String, dynamic>? data,
  ]) async {
    final stub = _manager?.matchStub(method, url);
    if (stub != null) {
      _manager?.recorded.add((method: method, url: url, data: data));
      return stub;
    }

    final client = io.HttpClient();
    try {
      final req = await client.openUrl(method, Uri.parse(url));
      _headers.forEach(req.headers.set);
      if (data != null) {
        req.headers.contentType = io.ContentType.json;
        req.write(jsonEncode(data));
      }
      final resp = await req.close();
      final body = await utf8.decodeStream(resp);
      final respHeaders = <String, String>{};
      resp.headers.forEach((k, v) => respHeaders[k] = v.join(', '));
      return HttpClientResponse(
        statusCode: resp.statusCode,
        body: body,
        headers: respHeaders,
      );
    } finally {
      client.close();
    }
  }
}

/// HTTP Client Manager supporting `Http::fake()` for testing.
class HttpClientManager {
  final Map<String, HttpClientResponse> _stubs = {};
  final List<({String method, String url, Map<String, dynamic>? data})> recorded = [];

  PendingHttpRequest withHeaders(Map<String, String> headers) =>
      PendingHttpRequest(this).withHeaders(headers);

  PendingHttpRequest withToken(String token) =>
      PendingHttpRequest(this).withToken(token);

  Future<HttpClientResponse> get(String url) => PendingHttpRequest(this).get(url);

  Future<HttpClientResponse> post(String url, [Map<String, dynamic>? data]) =>
      PendingHttpRequest(this).post(url, data);

  void fake(Map<String, HttpClientResponse> stubs) {
    _stubs.addAll(stubs);
  }

  HttpClientResponse? matchStub(String method, String url) {
    for (final entry in _stubs.entries) {
      if (Str.isMatch(entry.key, url)) {
        return entry.value;
      }
    }
    return null;
  }
}
