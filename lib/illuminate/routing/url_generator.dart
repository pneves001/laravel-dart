part of 'routing.dart';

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
