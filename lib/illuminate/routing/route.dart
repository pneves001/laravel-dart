part of 'routing.dart';

typedef RouteAction = FutureOr<dynamic> Function(Request request);

/// Represents a single registered route (`Illuminate\Routing\Route`).
class Route {
  final List<String> methods;
  String uri;
  final RouteAction action;
  String? routeName;
  String namePrefix = '';
  final List<dynamic> routeMiddleware = [];
  final Map<String, RegExp> wheres = {};
  final Map<String, String> _parameterNames = {};

  Route(this.methods, String uri, this.action) : uri = _normalizeUri(uri);

  static String _normalizeUri(String uri) {
    var clean = uri.trim();
    if (clean.isEmpty || clean == '/') return '/';
    if (clean.startsWith('/')) clean = clean.substring(1);
    if (clean.endsWith('/') && clean.length > 1) {
      clean = clean.substring(0, clean.length - 1);
    }
    return clean;
  }

  Route name(String name) {
    routeName = '$namePrefix$name';
    return this;
  }

  Route middleware(Object mw) {
    if (mw is Iterable) {
      routeMiddleware.addAll(mw);
    } else {
      routeMiddleware.add(mw);
    }
    return this;
  }

  Route where(String param, String pattern) {
    wheres[param] = RegExp('^$pattern\$');
    return this;
  }

  Route whereNumber(String param) => where(param, r'[0-9]+');
  Route whereAlpha(String param) => where(param, r'[a-zA-Z]+');
  Route whereAlphaNumeric(String param) => where(param, r'[a-zA-Z0-9]+');

  /// Attempt to match [requestPath] and extract route parameters.
  Map<String, String>? matches(String method, String requestPath) {
    if (!methods.contains(method.toUpperCase()) && !methods.contains('ANY')) {
      return null;
    }
    final normalizedPath = _normalizeUri(requestPath);
    if (uri == '/' && normalizedPath == '/') return {};

    final patternSegments = uri.split('/');
    final pathSegments = normalizedPath.split('/');

    final params = <String, String>{};
    for (var i = 0; i < patternSegments.length; i++) {
      final seg = patternSegments[i];
      final isParam = seg.startsWith('{') && seg.endsWith('}');
      if (!isParam) {
        if (i >= pathSegments.length || seg != pathSegments[i]) {
          return null;
        }
        continue;
      }

      final inner = seg.substring(1, seg.length - 1);
      final isOptional = inner.endsWith('?');
      final paramName = isOptional ? inner.substring(0, inner.length - 1) : inner;

      if (i >= pathSegments.length) {
        if (isOptional) continue;
        return null;
      }

      final value = pathSegments[i];
      final constraint = wheres[paramName];
      if (constraint != null && !constraint.hasMatch(value)) {
        return null;
      }
      params[paramName] = Uri.decodeComponent(value);
      _parameterNames[paramName] = value;
    }

    if (pathSegments.length > patternSegments.length) {
      return null;
    }
    return params;
  }
}
