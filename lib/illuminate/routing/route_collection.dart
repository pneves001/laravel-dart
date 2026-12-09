part of 'routing.dart';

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
