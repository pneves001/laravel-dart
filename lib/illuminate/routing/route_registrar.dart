part of 'routing.dart';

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
