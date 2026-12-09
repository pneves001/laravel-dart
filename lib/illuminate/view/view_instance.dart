part of 'view.dart';

/// View instance (`Illuminate\View\View`).
class View implements Renderable {
  final ViewFactory factory;
  final String viewName;
  final String path;
  final Map<String, dynamic> data;

  View(this.factory, this.viewName, this.path, [Map<String, dynamic>? data])
      : data = Map<String, dynamic>.from(data ?? const {});

  View withData(String key, dynamic value) {
    data[key] = value;
    return this;
  }

  @override
  FutureOr<String> render() {
    final template = File(path).readAsStringSync();
    final merged = {...factory.sharedData, ...data};
    return factory.compiler.renderString(template, merged);
  }
}
