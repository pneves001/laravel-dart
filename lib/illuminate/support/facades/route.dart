import '../../routing/routing.dart';
import 'helpers.dart';

class RouteFacade {
  RouteFacade._();
  static Router get _r => app().router;
  static Route get(String uri, RouteAction action) => _r.get(uri, action);
  static Route post(String uri, RouteAction action) => _r.post(uri, action);
  static Route put(String uri, RouteAction action) => _r.put(uri, action);
  static Route patch(String uri, RouteAction action) => _r.patch(uri, action);
  static Route delete(String uri, RouteAction action) => _r.delete(uri, action);
  static Route view(String uri, String viewName, [Map<String, dynamic> data = const {}]) =>
      _r.view(uri, viewName, data);
  static Route redirect(String uri, String destination, [int status = 302]) =>
      _r.redirect(uri, destination, status);
  static RouteRegistrar prefix(String p) => _r.prefix(p);
  static RouteRegistrar middleware(Object mw) => _r.middleware(mw);
  static bool has(String name) => _r.has(name);
}
