/// Illuminate\Routing ported to Dart.
library;

import 'dart:async';

import '../contracts/contracts.dart';
import '../events/dispatcher.dart';
import '../http/http.dart';
import '../pipeline/pipeline.dart';

typedef RouteAction = FutureOr<dynamic> Function(Request request);

/// Base Controller class (`App\Http\Controllers\Controller` / `Illuminate\Routing\Controller`).
abstract class Controller {
  final List<String> _middleware = [];

  void middleware(Object mw) {
    if (mw is String) {
      _middleware.add(mw);
    } else if (mw is Iterable<String>) {
      _middleware.addAll(mw);
    }
  }

  List<String> getMiddleware() => List.unmodifiable(_middleware);
}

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

/// Collection of registered routes with name & URL lookup.
class RouteCollection {
  final List<Route> _routes = [];
  final Map<String, Route> _namedRoutes = {};

  void add(Route route) {
    _routes.add(route);
    if (route.routeName != null) {
      _namedRoutes[route.routeName!] = route;
    }
  }

  void refreshNameLookups() {
    _namedRoutes.clear();
    for (final r in _routes) {
      if (r.routeName != null) {
        _namedRoutes[r.routeName!] = r;
      }
    }
  }

  List<Route> getRoutes() => List.unmodifiable(_routes);

  Route? getByName(String name) {
    if (_namedRoutes.containsKey(name)) return _namedRoutes[name];
    refreshNameLookups();
    return _namedRoutes[name];
  }

  bool hasNamedRoute(String name) => getByName(name) != null;

  ({Route route, Map<String, String> params})? match(Request request) {
    for (final r in _routes) {
      final params = r.matches(request.method, request.path);
      if (params != null) {
        return (route: r, params: params);
      }
    }
    return null;
  }
}

/// Fluent route group builder (`Route::prefix(...)->middleware(...)->group(...)`).
class RouteRegistrar {
  final Router _router;
  String? _prefix;
  String? _namePrefix;
  final List<dynamic> _middleware = [];

  RouteRegistrar(this._router);

  RouteRegistrar prefix(String prefix) {
    _prefix = prefix;
    return this;
  }

  RouteRegistrar name(String name) {
    _namePrefix = name;
    return this;
  }

  RouteRegistrar middleware(Object mw) {
    if (mw is Iterable) {
      _middleware.addAll(mw);
    } else {
      _middleware.add(mw);
    }
    return this;
  }

  void group(void Function() callback) {
    _router.group({
      if (_prefix != null) 'prefix': _prefix,
      if (_namePrefix != null) 'as': _namePrefix,
      if (_middleware.isNotEmpty) 'middleware': _middleware,
    }, callback);
  }
}

/// Laravel Router (`Illuminate\Routing\Router`).
class Router {
  final Dispatcher events;
  final ContainerContract container;
  final RouteCollection routes = RouteCollection();
  final Map<String, dynamic> _middlewareAliases = {};
  final Map<String, List<dynamic>> _middlewareGroups = {
    'web': [],
    'api': [],
  };
  final List<Map<String, dynamic>> _groupStack = [];

  Router(this.events, this.container);

  Route get(String uri, RouteAction action) => addRoute(['GET', 'HEAD'], uri, action);
  Route post(String uri, RouteAction action) => addRoute(['POST'], uri, action);
  Route put(String uri, RouteAction action) => addRoute(['PUT'], uri, action);
  Route patch(String uri, RouteAction action) => addRoute(['PATCH'], uri, action);
  Route delete(String uri, RouteAction action) => addRoute(['DELETE'], uri, action);
  Route options(String uri, RouteAction action) => addRoute(['OPTIONS'], uri, action);
  Route any(String uri, RouteAction action) => addRoute(['ANY'], uri, action);

  Route match(List<String> methods, String uri, RouteAction action) =>
      addRoute(methods.map((m) => m.toUpperCase()).toList(), uri, action);

  Route view(String uri, String viewName, [Map<String, dynamic> data = const {}]) {
    return get(uri, (request) {
      final viewFactory = container.make<dynamic>('view');
      return Response((viewFactory as dynamic).make(viewName, data).render());
    });
  }

  Route redirect(String uri, String destination, [int status = 302]) {
    return any(uri, (request) => RedirectResponse(destination, status));
  }

  RouteRegistrar prefix(String prefix) => RouteRegistrar(this).prefix(prefix);
  RouteRegistrar middleware(Object mw) => RouteRegistrar(this).middleware(mw);
  RouteRegistrar name(String prefix) => RouteRegistrar(this).name(prefix);

  void group(Map<String, dynamic> attributes, void Function() callback) {
    _groupStack.add(attributes);
    try {
      callback();
    } finally {
      _groupStack.removeLast();
    }
  }

  void aliasMiddleware(String name, dynamic middleware) {
    _middlewareAliases[name] = middleware;
  }

  void middlewareGroup(String name, List<dynamic> middleware) {
    _middlewareGroups[name] = List<dynamic>.from(middleware);
  }

  List<dynamic> getMiddlewareGroup(String name) =>
      List<dynamic>.from(_middlewareGroups[name] ?? const []);

  Route addRoute(List<String> methods, String uri, RouteAction action) {
    final fullUri = _prefixUri(uri);
    final route = Route(methods, fullUri, action);

    for (final grp in _groupStack) {
      if (grp['middleware'] != null) {
        route.middleware(grp['middleware'] as Object);
      }
      if (grp['as'] != null) {
        route.namePrefix = '${route.namePrefix}${grp['as']}';
      }
    }

    routes.add(route);
    return route;
  }

  String _prefixUri(String uri) {
    final prefixes = _groupStack
        .map((g) => g['prefix']?.toString() ?? '')
        .where((p) => p.isNotEmpty)
        .map((p) => p.replaceAll(RegExp(r'^/+|/+$'), ''))
        .toList();
    final cleanUri = uri.replaceAll(RegExp(r'^/+|/+$'), '');
    if (prefixes.isEmpty) return uri.isEmpty ? '/' : uri;
    final joined = [...prefixes, if (cleanUri.isNotEmpty) cleanUri].join('/');
    return joined.isEmpty ? '/' : joined;
  }

  bool has(String name) => routes.hasNamedRoute(name);

  Future<Response> dispatch(Request request) async {
    final matched = routes.match(request);
    if (matched == null) {
      throw NotFoundHttpException('The route ${request.path} could not be found.');
    }

    request.route = matched.route;
    request.routeParameters = matched.params;

    final resolvedMiddleware = _gatherRouteMiddleware(matched.route);
    final rawResult = await Pipeline<Request>(container)
        .send(request)
        .through(resolvedMiddleware)
        .then((req) async => toResponse(req, await matched.route.action(req)));

    return toResponse(request, rawResult);
  }

  List<dynamic> _gatherRouteMiddleware(Route route) {
    final out = <dynamic>[];
    for (final item in route.routeMiddleware) {
      if (item is String) {
        if (_middlewareGroups.containsKey(item)) {
          out.addAll(_middlewareGroups[item]!);
        } else if (_middlewareAliases.containsKey(item)) {
          out.add(_middlewareAliases[item]);
        } else {
          out.add(item);
        }
      } else {
        out.add(item);
      }
    }
    return out;
  }

  static Future<Response> toResponse(Request request, dynamic result) async {
    if (result is Response) return result;
    if (result is Renderable) {
      final html = await result.render();
      return Response(html);
    }
    if (result is Map || result is List || result is Jsonable) {
      return JsonResponse(result is Jsonable ? result.toJson() : result);
    }
    if (result == null) return Response('');
    return Response(result.toString());
  }
}

/// URL generator (`Illuminate\Routing\UrlGenerator`).
class UrlGenerator {
  final RouteCollection routes;
  String baseUrl;

  UrlGenerator(this.routes, {this.baseUrl = 'http://localhost:8000'});

  String to(String path, [Map<String, dynamic> query = const {}]) {
    final cleanBase = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$cleanBase$cleanPath');
    if (query.isEmpty) return uri.toString();
    return uri
        .replace(queryParameters: query.map((k, v) => MapEntry(k, v.toString())))
        .toString();
  }

  String route(String name, [Map<String, dynamic> parameters = const {}, bool absolute = true]) {
    final found = routes.getByName(name);
    if (found == null) {
      throw ArgumentError('Route [$name] not defined.');
    }

    var path = found.uri == '/' ? '/' : '/${found.uri}';
    final query = <String, dynamic>{};
    final remaining = Map<String, dynamic>.from(parameters);

    path = path.replaceAllMapped(RegExp(r'\{([a-zA-Z0-9_]+)\??\}'), (m) {
      final key = m[1]!;
      if (remaining.containsKey(key)) {
        return Uri.encodeComponent(remaining.remove(key).toString());
      }
      return '';
    });
    path = path.replaceAll(RegExp(r'/+'), '/');
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }

    remaining.forEach((k, v) => query[k] = v);
    if (!absolute) {
      if (query.isEmpty) return path;
      return Uri(path: path, queryParameters: query.map((k, v) => MapEntry(k, v.toString())))
          .toString();
    }
    return to(path, query);
  }
}

/// Redirector helper (`redirect()`).
class Redirector {
  final UrlGenerator url;
  Redirector(this.url);

  RedirectResponse to(String path, [int status = 302]) =>
      RedirectResponse(url.to(path), status);

  RedirectResponse route(String name, [Map<String, dynamic> params = const {}, int status = 302]) =>
      RedirectResponse(url.route(name, params), status);

  RedirectResponse away(String externalUrl, [int status = 302]) =>
      RedirectResponse(externalUrl, status);
}

/// ResponseFactory (`response()`).
class ResponseFactory {
  Response make([dynamic content = '', int status = 200, Map<String, String>? headers]) =>
      Response(content, status, headers);

  JsonResponse json(dynamic data, [int status = 200, Map<String, String>? headers]) =>
      JsonResponse(data, status, headers);

  Response noContent([int status = 204]) => Response('', status);

  RedirectResponse redirectTo(String path, [int status = 302]) =>
      RedirectResponse(path, status);
}
