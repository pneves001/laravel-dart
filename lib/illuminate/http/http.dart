/// Illuminate\Http ported to Dart (Request, Response, JsonResponse, RedirectResponse, UploadedFile, HttpClient, Middleware).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:shelf/shelf.dart' as shelf;

import '../contracts/contracts.dart';
import '../cookie/cookie.dart';
import '../support/support.dart';

/// Represents an uploaded file on an HTTP Request.
class UploadedFile {
  final String originalName;
  final String mimeType;
  final List<int> bytes;

  const UploadedFile({
    required this.originalName,
    required this.bytes,
    this.mimeType = 'application/octet-stream',
  });

  int get size => bytes.length;

  String get clientOriginalExtension {
    final idx = originalName.lastIndexOf('.');
    return idx == -1 ? '' : originalName.substring(idx + 1);
  }
}

/// Laravel HTTP Request (`Illuminate\Http\Request`).
class Request {
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final Map<String, dynamic> query;
  final Map<String, dynamic> body;
  final Map<String, String> cookies;
  final Map<String, UploadedFile> files;
  final String rawBody;
  final String ip;

  Map<String, String> routeParameters = {};
  dynamic route;
  dynamic session;
  dynamic Function()? userResolver;

  Request({
    required String method,
    required this.uri,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
    Map<String, String>? cookies,
    Map<String, UploadedFile>? files,
    this.rawBody = '',
    this.ip = '127.0.0.1',
  })  : method = method.toUpperCase(),
        headers = {
          for (final e in (headers ?? const {}).entries)
            e.key.toLowerCase(): e.value,
        },
        query = Map<String, dynamic>.from(query ?? uri.queryParameters),
        body = Map<String, dynamic>.from(body ?? const {}),
        cookies = Map<String, String>.from(cookies ?? const {}),
        files = Map<String, UploadedFile>.from(files ?? const {});

  factory Request.create(
    String uriString, {
    String method = 'GET',
    Map<String, dynamic> parameters = const {},
    Map<String, String> cookies = const {},
    Map<String, String> headers = const {},
    String content = '',
  }) {
    final parsed = Uri.parse(uriString.startsWith('http')
        ? uriString
        : 'http://localhost${uriString.startsWith('/') ? '' : '/'}$uriString');
    final isGetLike = method.toUpperCase() == 'GET' || method.toUpperCase() == 'HEAD';
    final queryMap = <String, dynamic>{...parsed.queryParameters};
    final bodyMap = <String, dynamic>{};

    if (isGetLike) {
      queryMap.addAll(parameters);
    } else {
      bodyMap.addAll(parameters);
    }

    final normalizedHeaders = {
      for (final e in headers.entries) e.key.toLowerCase(): e.value,
    };

    if (content.isNotEmpty &&
        (normalizedHeaders['content-type']?.contains('application/json') ??
            false)) {
      try {
        final decoded = jsonDecode(content);
        if (decoded is Map<String, dynamic>) {
          bodyMap.addAll(decoded);
        }
      } catch (_) {}
    }

    return Request(
      method: method,
      uri: parsed,
      headers: normalizedHeaders,
      query: queryMap,
      body: bodyMap,
      cookies: cookies,
      rawBody: content,
    );
  }

  static Future<Request> fromShelf(
    shelf.Request shelfReq, {
    bool trustProxies = false,
  }) async {
    final raw = await shelfReq.readAsString();
    final hdrs = <String, String>{
      for (final e in shelfReq.headers.entries) e.key.toLowerCase(): e.value,
    };

    final cookies = <String, String>{};
    final cookieHeader = hdrs['cookie'];
    if (cookieHeader != null && cookieHeader.isNotEmpty) {
      for (final part in cookieHeader.split(';')) {
        final idx = part.indexOf('=');
        if (idx > 0) {
          final k = Uri.decodeComponent(part.substring(0, idx).trim());
          final v = Uri.decodeComponent(part.substring(idx + 1).trim());
          cookies[k] = v;
        }
      }
    }

    final bodyMap = <String, dynamic>{};
    final ct = hdrs['content-type'] ?? '';
    if (raw.isNotEmpty) {
      if (ct.contains('application/json')) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            bodyMap.addAll(decoded);
          }
        } catch (_) {}
      } else if (ct.contains('application/x-www-form-urlencoded')) {
        bodyMap.addAll(Uri.splitQueryString(raw));
      }
    }

    final connInfo = shelfReq.context['shelf.io.connection_info'];
    final peerIp = connInfo is io.HttpConnectionInfo
        ? connInfo.remoteAddress.address
        : '127.0.0.1';
    final forwarded = hdrs['x-forwarded-for']?.split(',').first.trim();
    final remoteIp = (trustProxies && forwarded != null && forwarded.isNotEmpty)
        ? forwarded
        : peerIp;

    return Request(
      method: shelfReq.method,
      uri: shelfReq.requestedUri,
      headers: hdrs,
      query: Map<String, dynamic>.from(shelfReq.url.queryParameters),
      body: bodyMap,
      cookies: cookies,
      rawBody: raw,
      ip: remoteIp,
    );
  }

  String get path {
    final p = uri.path;
    if (p.isEmpty || p == '/') return '/';
    return p.startsWith('/') ? p.substring(1) : p;
  }

  String fullUrl() => uri.toString();

  String url() => uri.replace(queryParameters: const {}).toString();

  bool isMethod(String m) => method == m.toUpperCase();

  bool isPath(String pattern) {
    final normalized = path == '/' ? '/' : path;
    final cleanPattern = pattern.startsWith('/') ? pattern.substring(1) : pattern;
    return Str.isMatch(cleanPattern, normalized);
  }

  String? header(String key, [String? defaultValue]) =>
      headers[key.toLowerCase()] ?? defaultValue;

  bool hasHeader(String key) => headers.containsKey(key.toLowerCase());

  bool expectsJson() {
    final accept = header('accept', '')!;
    return isAjax() || accept.contains('application/json') || accept.contains('+json');
  }

  bool wantsJson() {
    final accept = header('accept', '')!;
    return accept.contains('application/json') || accept.contains('+json');
  }

  bool isAjax() => header('x-requested-with') == 'XMLHttpRequest';

  String? bearerToken() {
    final auth = header('authorization', '')!;
    if (auth.toLowerCase().startsWith('bearer ')) {
      return auth.substring(7).trim();
    }
    return null;
  }

  Map<String, dynamic> all() => {...query, ...body};

  dynamic input([String? key, dynamic defaultValue]) {
    final data = all();
    if (key == null) return data;
    return Arr.get(data, key, defaultValue);
  }

  bool has(String key) => Arr.has(all(), key);

  bool filled(String key) {
    final v = input(key);
    return v != null && v.toString().trim().isNotEmpty;
  }

  Map<String, dynamic> only(Iterable<String> keys) => Arr.only(all(), keys);

  Map<String, dynamic> except(Iterable<String> keys) => Arr.except(all(), keys);

  String string(String key, [String defaultValue = '']) =>
      input(key)?.toString() ?? defaultValue;

  int integer(String key, [int defaultValue = 0]) {
    final v = input(key);
    if (v is int) return v;
    return int.tryParse(v?.toString() ?? '') ?? defaultValue;
  }

  bool boolean(String key, [bool defaultValue = false]) {
    final v = input(key);
    if (v is bool) return v;
    if (v == null) return defaultValue;
    final s = v.toString().toLowerCase();
    return s == '1' || s == 'true' || s == 'on' || s == 'yes';
  }

  String? cookie(String key, [String? defaultValue]) => cookies[key] ?? defaultValue;

  String? routeParam(String key, [String? defaultValue]) =>
      routeParameters[key] ?? defaultValue;

  dynamic user() => userResolver?.call();
}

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

/// Built-in middleware: TrimStrings.
class TrimStrings implements HttpMiddleware {
  final Set<String> except;
  TrimStrings({this.except = const {'password', 'password_confirmation', 'current_password'}});

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) {
    if (request is Request) {
      for (final key in request.body.keys.toList()) {
        if (!except.contains(key) && request.body[key] is String) {
          request.body[key] = (request.body[key] as String).trim();
        }
      }
    }
    return next(request);
  }
}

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

/// Built-in middleware: ThrottleRequests (`Illuminate\Routing\Middleware\ThrottleRequests`).
class ThrottleRequests implements HttpMiddleware {
  final int maxAttempts;
  final Duration decayDuration;
  final Map<String, List<DateTime>> _hits = {};

  ThrottleRequests({
    this.maxAttempts = 60,
    this.decayDuration = const Duration(minutes: 1),
  });

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) async {
    final req = request is Request ? request : null;
    final key = req != null ? '${req.ip}:${req.path}' : 'global';
    final now = DateTime.now().toUtc();
    final cutoff = now.subtract(decayDuration);
    final bucket = (_hits[key] ??= <DateTime>[])
      ..removeWhere((t) => t.isBefore(cutoff));

    if (bucket.length >= maxAttempts) {
      final retryAfter = bucket.first.add(decayDuration).difference(now).inSeconds.clamp(1, decayDuration.inSeconds);
      return JsonResponse(
        {'message': 'Too Many Attempts.'},
        429,
        {
          'retry-after': '$retryAfter',
          'x-ratelimit-limit': '$maxAttempts',
          'x-ratelimit-remaining': '0',
        },
      );
    }

    bucket.add(now);
    final remaining = (maxAttempts - bucket.length).clamp(0, maxAttempts);
    final response = await next(request);
    if (response is Response) {
      response.header('x-ratelimit-limit', '$maxAttempts');
      response.header('x-ratelimit-remaining', '$remaining');
    }
    return response;
  }
}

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
