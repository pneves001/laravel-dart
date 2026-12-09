part of 'http.dart';

/// Laravel HTTP Response (`Illuminate\Http\Response`).
class Response {
  int statusCode;
  String body;
  final Map<String, String> headers;
  final List<Cookie> cookies;

  Response([
    dynamic content = '',
    this.statusCode = 200,
    Map<String, String>? headers,
  ])  : body = content?.toString() ?? '',
        headers = {
          'content-type': 'text/html; charset=utf-8',
          if (headers != null)
            for (final e in headers.entries)
              e.key.toLowerCase(): _sanitizeHeaderValue(e.value),
        },
        cookies = [];

  static String _sanitizeHeaderValue(String val) =>
      val.replaceAll('\r', '').replaceAll('\n', '');

  Response header(String name, String value) {
    headers[name.toLowerCase()] = _sanitizeHeaderValue(value);
    return this;
  }

  Response withHeaders(Map<String, String> newHeaders) {
    newHeaders.forEach(header);
    return this;
  }

  Response withCookie(Cookie cookie) {
    cookies.add(cookie);
    return this;
  }

  Response setStatusCode(int code) {
    statusCode = code;
    return this;
  }

  shelf.Response toShelf() {
    final allHeaders = <String, Object>{...headers};
    if (cookies.isNotEmpty) {
      allHeaders['set-cookie'] = cookies.map((c) => c.toSetCookieHeader()).toList();
    }
    return shelf.Response(statusCode, body: body, headers: allHeaders);
  }
}
