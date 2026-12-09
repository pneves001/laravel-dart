part of 'scout.dart';

/// Abstract Scout Engine (`Laravel\Scout\Engines\Engine`).
abstract class ScoutEngine {
  FutureOr<void> update(List<Model> models);
  FutureOr<void> delete(List<Model> models);
  FutureOr<Map<String, dynamic>> search(ScoutQuery query);
  FutureOr<Map<String, dynamic>> paginate(ScoutQuery query, int perPage, int page);
  FutureOr<List<dynamic>> mapIds(Map<String, dynamic> results);
  FutureOr<List<T>> map<T extends Model>(
      Map<String, dynamic> results, T Function() modelFactory);
  FutureOr<void> flush(Model sampleModel);
}

/// Scout Engine Manager (`Laravel\Scout\EngineManager`).
class ScoutEngineManager {
  final Map<String, ScoutEngine> _engines = {
    'null': NullScoutEngine(),
    'collection': CollectionScoutEngine(),
  };
  String _defaultEngine;

  ScoutEngineManager({String defaultEngine = 'collection'})
      : _defaultEngine = defaultEngine;

  void addEngine(String name, ScoutEngine engine) => _engines[name] = engine;
  void setDefaultEngine(String name) => _defaultEngine = name;

  ScoutEngine engine([String? name]) {
    final key = name ?? _defaultEngine;
    return _engines[key] ??
        (throw StateError('Scout engine [$key] is not defined.'));
  }
}
