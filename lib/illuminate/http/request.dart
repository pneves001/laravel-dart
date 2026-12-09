part of 'http.dart';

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
