part of 'support.dart';

/// Static facade registry matching `Illuminate\Support\Facades\Facade`.
abstract class Facade {
  static dynamic _app;

  static void setFacadeApplication(dynamic app) {
    _app = app;
  }

  static dynamic getFacadeApplication() => _app;

  static T resolve<T>(Object key) {
    if (_app == null) {
      throw StateError('A facade root has not been set.');
    }
    return (_app as ContainerContract).make<T>(key);
  }
}
