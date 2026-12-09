import 'dart:async';
import 'dart:convert';

import '../../illuminate/http/http.dart';
import '../../illuminate/session/session.dart';
import 'props.dart';

/// Inertia server-side response builder (`Inertia\Inertia`).
class Inertia {
  static final Map<String, dynamic> _shared = {};
  static String rootView = 'app';
  static String Function()? _versionResolver;

  Inertia._();

  /// Share a single key/value across all Inertia responses.
  static void share(String key, dynamic value) {
    _shared[key] = value;
  }

  /// Share multiple key/values across all Inertia responses.
  static void shareMap(Map<String, dynamic> values) {
    _shared.addAll(values);
  }

  /// Retrieve all shared props (read-only view).
  static Map<String, dynamic> getShared() => Map<String, dynamic>.unmodifiable(_shared);

  /// Clear all shared props (primarily for test isolation).
  static void flushShared() {
    _shared.clear();
  }

  /// Configure asset version resolver or static string version.
  static void version(Object? versionOrResolver) {
    if (versionOrResolver == null) {
      _versionResolver = null;
    } else if (versionOrResolver is String Function()) {
      _versionResolver = versionOrResolver;
    } else {
      final v = versionOrResolver.toString();
      _versionResolver = () => v;
    }
  }

  static String getVersion() => _versionResolver?.call() ?? '1';

  static LazyProp lazy(FutureOr<dynamic> Function() callback) => LazyProp(callback);

  static DeferProp defer(FutureOr<dynamic> Function() callback, [String group = 'default']) =>
      DeferProp(callback, group);

  static AlwaysProp always(dynamic value) => AlwaysProp(value);

  /// Issue an external/hard browser redirect even when invoked over an XHR Inertia request.
  static Response location(String url) {
    return Response('', 409, {'x-inertia-location': url});
  }

  /// Render an Inertia component as either JSON (`X-Inertia: true`) or initial HTML root shell.
  static Future<Response> render(
    Request request,
    String component, [
    Map<String, dynamic> props = const {},
    String? title,
  ]) async {
    final currentVersion = getVersion();
    final isInertiaXhr = request.header('x-inertia')?.toLowerCase() == 'true';

    // Handle asset version mismatch per Inertia protocol (GET only)
    if (isInertiaXhr && request.method == 'GET') {
      final clientVersion = request.header('x-inertia-version');
      if (clientVersion != null && clientVersion != currentVersion) {
        return location(request.uri.toString());
      }
    }

    final merged = <String, dynamic>{..._shared, ...props};
    _mergeRequestShared(request, merged);

    final partialComponent = request.header('x-inertia-partial-component');
    final isPartial = isInertiaXhr &&
        partialComponent != null &&
        partialComponent == component;
    final onlyKeys = isPartial ? _parseHeaderSet(request.header('x-inertia-partial-data')) : null;
    final exceptKeys = isPartial
        ? (_parseHeaderSet(request.header('x-inertia-partial-except')) ?? const <String>{})
        : const <String>{};

    final deferredGroups = <String, List<String>>{};
    final resolvedProps = <String, dynamic>{};

    for (final entry in merged.entries) {
      final key = entry.key;
      final val = entry.value;

      if (val is AlwaysProp) {
        resolvedProps[key] = await resolveInertiaValue(val.value);
        continue;
      }

      if (isPartial) {
        if (onlyKeys != null && !onlyKeys.contains(key)) continue;
        if (exceptKeys.contains(key)) continue;
        resolvedProps[key] = await resolveInertiaValue(val);
      } else {
        if (val is LazyProp) continue;
        if (val is DeferProp) {
          (deferredGroups[val.group] ??= []).add(key);
          continue;
        }
        resolvedProps[key] = await resolveInertiaValue(val);
      }
    }

    final reqUrl = request.uri.hasQuery
        ? '/${request.path == '/' ? '' : request.path}?${request.uri.query}'
        : (request.path == '/' ? '/' : '/${request.path}');

    final page = <String, dynamic>{
      'component': component,
      'props': resolvedProps,
      'url': reqUrl,
      'version': currentVersion,
      if (!isPartial && deferredGroups.isNotEmpty) 'deferredProps': deferredGroups,
    };

    if (isInertiaXhr) {
      return JsonResponse(page, 200, {'x-inertia': 'true', 'vary': 'X-Inertia'});
    }

    return Response(_buildRootHtml(request, page, title), 200, {'vary': 'X-Inertia'});
  }

  static void _mergeRequestShared(Request request, Map<String, dynamic> merged) {
    final reqShared = request.headers['x-laravel-inertia-shared'];
    if (reqShared == null || reqShared.isEmpty) return;
    try {
      final decoded = jsonDecode(reqShared);
      if (decoded is Map<String, dynamic>) {
        for (final e in decoded.entries) {
          merged.putIfAbsent(e.key, () => e.value);
        }
      }
    } catch (_) {}
  }

  static Set<String>? _parseHeaderSet(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet();
  }

  static String _buildRootHtml(
    Request request,
    Map<String, dynamic> page,
    String? title,
  ) {
    final pageJson = jsonEncode(page);
    const attrEscape = HtmlEscape(HtmlEscapeMode.attribute);
    const htmlEscape = HtmlEscape(HtmlEscapeMode.element);
    final csrf = request.session is SessionStore
        ? (request.session as SessionStore).token()
        : '';
    final docTitle = title ?? _shared['name']?.toString() ?? 'Laravel';

    return '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="csrf-token" content="${attrEscape.convert(csrf)}">
  <title>${htmlEscape.convert(docTitle)}</title>
  <script>
    (function () {
      const appearance = localStorage.getItem('appearance') || 'system';
      if (appearance === 'dark' || (appearance === 'system' && window.matchMedia('(prefers-color-scheme: dark)').matches)) {
        document.documentElement.classList.add('dark');
      }
    })();
  </script>
</head>
<body class="font-sans antialiased">
  <div id="app" data-page="${attrEscape.convert(pageJson)}"></div>
</body>
</html>''';
  }
}
