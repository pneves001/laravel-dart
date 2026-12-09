part of 'routing.dart';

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
