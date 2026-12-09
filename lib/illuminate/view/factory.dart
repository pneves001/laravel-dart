part of 'view.dart';

/// View Factory (`Illuminate\View\Factory`).
class ViewFactory {
  final ViewFinder finder;
  late final BladeCompiler compiler;
  final Map<String, dynamic> sharedData = {};

  bool Function(String name)? hasNamedRoute;
  dynamic Function(String key)? configLookup;
  String Function(String name)? routeLookup;
  String Function(String path)? urlLookup;
  String Function(String path)? publicPathLookup;
  String Function()? localeLookup;
  String Function()? versionLookup;

  ViewFactory(
    this.finder, {
    this.hasNamedRoute,
    this.configLookup,
    this.routeLookup,
    this.urlLookup,
    this.publicPathLookup,
    this.localeLookup,
    this.versionLookup,
  }) {
    compiler = BladeCompiler(this);
  }

  void share(String key, dynamic value) => sharedData[key] = value;

  bool exists(String name) => finder.exists(name);

  String readRaw(String name) => File(finder.find(name)).readAsStringSync();

  View make(String name, [Map<String, dynamic> data = const {}]) {
    final path = finder.find(name);
    return View(this, name, path, data);
  }

  String render(String name, [Map<String, dynamic> data = const {}]) {
    return make(name, data).render() as String;
  }
}
