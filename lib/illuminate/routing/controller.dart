part of 'routing.dart';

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
