part of 'scout.dart';

/// Mixin for searchable Eloquent models (`Laravel\Scout\Searchable`).
mixin Searchable on Model {
  String searchableAs() => table;
  bool shouldBeSearchable() => true;
  Map<String, dynamic> toSearchableArray() => toArray();

  Future<void> searchable(ScoutEngine engine) async {
    await engine.update([this]);
  }

  Future<void> unsearchable(ScoutEngine engine) async {
    await engine.delete([this]);
  }

  static SearchBuilder<T> search<T extends Model>(
    T Function() factory,
    String query,
    ScoutEngine engine,
  ) {
    return SearchBuilder<T>(factory, engine, query);
  }
}
