part of 'http.dart';

/// Redirect Response (`Illuminate\Http\RedirectResponse`).
class RedirectResponse extends Response {
  final String targetUrl;

  RedirectResponse._internal(
    this.targetUrl,
    String escapedUrl,
    int statusCode,
    Map<String, String>? headers,
  ) : super(
          '<!DOCTYPE html><html><head><meta http-equiv="refresh" content="0;url=$escapedUrl"></head><body>Redirecting to <a href="$escapedUrl">$escapedUrl</a>.</body></html>',
          statusCode,
          {
            'location': targetUrl,
            'content-type': 'text/html; charset=utf-8',
            if (headers != null) ...headers,
          },
        );

  factory RedirectResponse(
    String targetUrl, [
    int statusCode = 302,
    Map<String, String>? headers,
  ]) {
    final safeTarget = Response._sanitizeHeaderValue(targetUrl);
    final escaped = const HtmlEscape(HtmlEscapeMode.attribute).convert(safeTarget);
    return RedirectResponse._internal(safeTarget, escaped, statusCode, headers);
  }
}
