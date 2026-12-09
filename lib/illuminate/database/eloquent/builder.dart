part of '../database.dart';

/// Eloquent Query Builder (`Illuminate\Database\Eloquent\Builder`).
class EloquentBuilder<T extends Model> {
  final T Function() factory;
  late final QueryBuilder _query;

  EloquentBuilder(this.factory, [DatabaseConnection? conn]) {
    final sample = factory();
    _query = (conn ?? sample.connection).table(sample.table);
  }

  EloquentBuilder<T> where(String col, [dynamic opOrVal, dynamic val]) {
    _query.where(col, opOrVal, val);
    return this;
  }

  EloquentBuilder<T> orderBy(String col, [String dir = 'asc']) {
    _query.orderBy(col, dir);
    return this;
  }

  EloquentBuilder<T> limit(int n) {
    _query.limit(n);
    return this;
  }

  List<T> get() =>
      _query.get().map((row) => factory()..hydrateFromRow(row)).toList();

  Future<List<T>> getAsync() async => (await _query.getAsync())
      .map((row) => factory()..hydrateFromRow(row))
      .toList();

  T? first() {
    final row = _query.first();
    if (row == null) return null;
    return factory()..hydrateFromRow(row);
  }

  Future<T?> firstAsync() async {
    final row = await _query.firstAsync();
    if (row == null) return null;
    return factory()..hydrateFromRow(row);
  }

  T? find(dynamic id) {
    final sample = factory();
    return where(sample.primaryKey, id).first();
  }

  Future<T?> findAsync(dynamic id) {
    final sample = factory();
    return where(sample.primaryKey, id).firstAsync();
  }

  T findOrFail(dynamic id) {
    final model = find(id);
    if (model == null) {
      throw NotFoundHttpException(
          'No query results for model [${T.toString()}] $id');
    }
    return model;
  }

  T create(Map<String, dynamic> attributes) {
    final model = factory()..fill(attributes);
    model.save();
    return model;
  }

  Future<T> createAsync(Map<String, dynamic> attributes) async {
    final model = factory()..fill(attributes);
    await model.saveAsync();
    return model;
  }

  int count() => _query.count();
  Future<int> countAsync() => _query.countAsync();
}
