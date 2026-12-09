part of 'scout.dart';

/// Search query descriptor passed to Scout engines (`Laravel\Scout\Builder`).
class ScoutQuery {
  final String indexName;
  final String query;
  final Map<String, dynamic> wheres;
  final List<({String column, String direction})> orders;
  final int? limit;
  final int page;
  final int perPage;

  const ScoutQuery({
    required this.indexName,
    required this.query,
    this.wheres = const {},
    this.orders = const [],
    this.limit,
    this.page = 1,
    this.perPage = 15,
  });
}

/// Fluent Search Builder (`Laravel\Scout\Builder`).
class SearchBuilder<T extends Model> {
  final T Function() modelFactory;
  final ScoutEngine engine;
  final String query;
  final Map<String, dynamic> _wheres = {};
  final List<({String column, String direction})> _orders = [];
  int? _limit;

  SearchBuilder(this.modelFactory, this.engine, this.query);

  SearchBuilder<T> where(String field, dynamic value) {
    _wheres[field] = value;
    return this;
  }

  SearchBuilder<T> orderBy(String column, [String direction = 'asc']) {
    _orders.add((column: column, direction: direction.toLowerCase()));
    return this;
  }

  SearchBuilder<T> take(int limit) {
    _limit = limit;
    return this;
  }

  ScoutQuery _toQuery({int page = 1, int perPage = 15}) {
    final sample = modelFactory();
    final index = sample is Searchable ? sample.searchableAs() : sample.table;
    return ScoutQuery(
      indexName: index,
      query: query,
      wheres: _wheres,
      orders: _orders,
      limit: _limit,
      page: page,
      perPage: perPage,
    );
  }

  Future<Map<String, dynamic>> raw() async => await engine.search(_toQuery());

  Future<List<dynamic>> keys() async {
    final res = await raw();
    return await engine.mapIds(res);
  }

  Future<List<T>> get() async {
    final res = await raw();
    return await engine.map<T>(res, modelFactory);
  }

  Future<LengthAwarePaginator<T>> paginate([int perPage = 15, int page = 1]) async {
    final res = await engine.paginate(_toQuery(page: page, perPage: perPage), perPage, page);
    final items = await engine.map<T>(res, modelFactory);
    final total = (res['total'] as num?)?.toInt() ?? items.length;
    return LengthAwarePaginator<T>(
      items,
      total: total,
      perPage: perPage,
      currentPage: page,
    );
  }
}
