part of '../scout.dart';

/// No-op engine (`null` driver).
class NullScoutEngine extends ScoutEngine {
  @override
  void update(List<Model> models) {}
  @override
  void delete(List<Model> models) {}
  @override
  Map<String, dynamic> search(ScoutQuery query) => {'hits': const [], 'total': 0};
  @override
  Map<String, dynamic> paginate(ScoutQuery query, int perPage, int page) =>
      search(query);
  @override
  List<dynamic> mapIds(Map<String, dynamic> results) => const [];
  @override
  List<T> map<T extends Model>(
          Map<String, dynamic> results, T Function() modelFactory) =>
      const [];
  @override
  void flush(Model sampleModel) {}
}
