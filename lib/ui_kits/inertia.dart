/// Inertia.js v2 server-side protocol & middleware for Laravel Dart UI Kits
/// (powers React, Vue, Svelte Starter Kits, Breeze React/Vue, and Jetstream Inertia).
library;

import 'dart:async';
import 'dart:convert';

import '../illuminate/contracts/contracts.dart';
import '../illuminate/http/http.dart';
import '../illuminate/session/session.dart';

/// Marks a prop to be excluded on initial visits and resolved only during partial reloads.
class LazyProp {
  final FutureOr<dynamic> Function() callback;
  const LazyProp(this.callback);
}

/// Marks a prop as deferred so it resolves asynchronously after initial paint or in partial reloads.
class DeferProp {
  final FutureOr<dynamic> Function() callback;
  final String group;
  const DeferProp(this.callback, [this.group = 'default']);
}

/// Marks a prop to always be included in both full and partial Inertia responses.
class AlwaysProp {
  final dynamic value;
  const AlwaysProp(this.value);
}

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

    final merged = <String, dynamic>{
      ..._shared,
      ...props,
    };

    // Request-scoped props stashed by HandleInertiaRequests middleware
    final reqShared = request.headers['x-laravel-inertia-shared'];
    if (reqShared != null && reqShared.isNotEmpty) {
      try {
        final decoded = jsonDecode(reqShared);
        if (decoded is Map<String, dynamic>) {
          for (final e in decoded.entries) {
            merged.putIfAbsent(e.key, () => e.value);
          }
        }
      } catch (_) {}
    }

    final partialComponent = request.header('x-inertia-partial-component');
    final isPartial = isInertiaXhr &&
        partialComponent != null &&
        partialComponent == component;

    Set<String>? onlyKeys;
    if (isPartial) {
      final onlyRaw = request.header('x-inertia-partial-data');
      if (onlyRaw != null && onlyRaw.trim().isNotEmpty) {
        onlyKeys = onlyRaw
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toSet();
      }
    }

    Set<String> exceptKeys = const {};
    if (isPartial) {
      final exceptRaw = request.header('x-inertia-partial-except');
      if (exceptRaw != null && exceptRaw.trim().isNotEmpty) {
        exceptKeys = exceptRaw
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toSet();
      }
    }

    final deferredGroups = <String, List<String>>{};
    final resolvedProps = <String, dynamic>{};

    for (final entry in merged.entries) {
      final key = entry.key;
      final val = entry.value;

      if (val is AlwaysProp) {
        resolvedProps[key] = await _resolveValue(val.value);
        continue;
      }

      if (isPartial) {
        if (onlyKeys != null && !onlyKeys.contains(key)) continue;
        if (exceptKeys.contains(key)) continue;
        resolvedProps[key] = await _resolveValue(val);
      } else {
        if (val is LazyProp) continue;
        if (val is DeferProp) {
          (deferredGroups[val.group] ??= []).add(key);
          continue;
        }
        resolvedProps[key] = await _resolveValue(val);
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
      return JsonResponse(
        page,
        200,
        {
          'x-inertia': 'true',
          'vary': 'X-Inertia',
        },
      );
    }

    final pageJson = jsonEncode(page);
    const attrEscape = HtmlEscape(HtmlEscapeMode.attribute);
    const htmlEscape = HtmlEscape(HtmlEscapeMode.element);
    final csrf = request.session is SessionStore
        ? (request.session as SessionStore).token()
        : '';
    final docTitle = title ?? _shared['name']?.toString() ?? 'Laravel';

    final html = '''<!DOCTYPE html>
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

    return Response(html, 200, {'vary': 'X-Inertia'});
  }

  static Future<dynamic> _resolveValue(dynamic value) async {
    if (value is LazyProp) return await _resolveValue(await value.callback());
    if (value is DeferProp) return await _resolveValue(await value.callback());
    if (value is AlwaysProp) return await _resolveValue(value.value);
    if (value is Future) return await _resolveValue(await value);
    if (value is Function) return await _resolveValue(await value());
    if (value is Arrayable) return value.toArray();
    if (value is Map) {
      final out = <String, dynamic>{};
      for (final e in value.entries) {
        out[e.key.toString()] = await _resolveValue(e.value);
      }
      return out;
    }
    if (value is List) {
      return Future.wait(value.map(_resolveValue));
    }
    return value;
  }
}

/// Middleware matching `App\Http\Middleware\HandleInertiaRequests` in Starter Kits, Breeze & Jetstream.
class HandleInertiaRequests implements HttpMiddleware {
  final String appName;
  final Map<String, dynamic> Function(Request request)? sharedResolver;

  HandleInertiaRequests({
    this.appName = 'Laravel',
    this.sharedResolver,
  });

  @override
  FutureOr<dynamic> handle(
    dynamic request,
    FutureOr<dynamic> Function(dynamic request) next,
  ) async {
    if (request is Request) {
      final user = request.user();
      Map<String, dynamic>? safeUser;
      if (user is Arrayable) {
        final raw = Map<String, dynamic>.from(user.toArray());
        raw.remove('password');
        raw.remove('remember_token');
        raw.remove('two_factor_secret');
        raw.remove('two_factor_recovery_codes');
        safeUser = raw;
      } else if (user is Authenticatable) {
        safeUser = {'id': user.getAuthIdentifier()};
      }

      final session = request.session is SessionStore
          ? request.session as SessionStore
          : null;
      final errors = session?.get('errors') ?? <String, dynamic>{};
      final status = session?.get('status');
      final flash = <String, dynamic>{
        if (status != null) 'status': status,
      };

      final extra = sharedResolver?.call(request) ?? const <String, dynamic>{};

      Inertia.share('name', appName);
      Inertia.share('auth', {'user': safeUser});
      Inertia.share('errors', errors);
      Inertia.share('flash', flash);
      Inertia.share('sidebarOpen', true);
      if (extra.isNotEmpty) {
        Inertia.shareMap(extra);
      }
    }

    return next(request);
  }
}
