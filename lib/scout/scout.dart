/// Laravel Scout ported to Dart (Searchable mixin, SearchBuilder, Database/Collection/Meilisearch/Algolia/Null engines).
library;

import 'dart:async';
import 'dart:convert';

import '../illuminate/database/database.dart';
import '../illuminate/http/http.dart';
import '../illuminate/pagination/pagination.dart';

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

/// In-memory Collection Scout Engine (`collection` driver).
class CollectionScoutEngine extends ScoutEngine {
  final Map<String, Map<dynamic, Map<String, dynamic>>> _indexes = {};

  @override
  void update(List<Model> models) {
    for (final m in models) {
      if (m is Searchable && !m.shouldBeSearchable()) continue;
      final index = m is Searchable ? m.searchableAs() : m.table;
      final doc = m is Searchable ? m.toSearchableArray() : m.toArray();
      final key = m.id;
      if (key != null) {
        _indexes.putIfAbsent(index, () => {})[key] = {
          ...doc,
          '_id': key,
          '_row': Map<String, dynamic>.from(m.attributes),
        };
      }
    }
  }

  @override
  void delete(List<Model> models) {
    for (final m in models) {
      final index = m is Searchable ? m.searchableAs() : m.table;
      _indexes[index]?.remove(m.id);
    }
  }

  @override
  Map<String, dynamic> search(ScoutQuery query) {
    final docs = (_indexes[query.indexName]?.values ?? const []).toList();
    final needle = query.query.trim().toLowerCase();

    var matched = docs.where((doc) {
      for (final entry in query.wheres.entries) {
        if (doc[entry.key] != entry.value) return false;
      }
      if (needle.isEmpty) return true;
      return doc.entries.any((e) =>
          e.key != '_row' &&
          e.value != null &&
          e.value.toString().toLowerCase().contains(needle));
    }).toList();

    for (final o in query.orders.reversed) {
      matched.sort((a, b) {
        final av = (a[o.column] ?? '').toString();
        final bv = (b[o.column] ?? '').toString();
        return o.direction == 'desc' ? bv.compareTo(av) : av.compareTo(bv);
      });
    }

    final total = matched.length;
    if (query.limit != null && matched.length > query.limit!) {
      matched = matched.sublist(0, query.limit!);
    }
    return {'hits': matched, 'total': total};
  }

  @override
  Map<String, dynamic> paginate(ScoutQuery query, int perPage, int page) {
    final full = search(query);
    final hits = (full['hits'] as List).cast<Map<String, dynamic>>();
    final offset = (page - 1) * perPage;
    final slice = offset >= hits.length
        ? const <Map<String, dynamic>>[]
        : hits.sublist(offset, (offset + perPage).clamp(0, hits.length));
    return {'hits': slice, 'total': full['total']};
  }

  @override
  List<dynamic> mapIds(Map<String, dynamic> results) =>
      (results['hits'] as List).map((h) => (h as Map)['_id']).toList();

  @override
  List<T> map<T extends Model>(
      Map<String, dynamic> results, T Function() modelFactory) {
    final hits = (results['hits'] as List).cast<Map<String, dynamic>>();
    return hits.map((h) {
      final row = (h['_row'] as Map<String, dynamic>?) ?? h;
      return modelFactory()..hydrateFromRow(row);
    }).toList();
  }

  @override
  void flush(Model sampleModel) {
    final index =
        sampleModel is Searchable ? sampleModel.searchableAs() : sampleModel.table;
    _indexes.remove(index);
  }
}

/// SQL LIKE full-text Scout Engine (`database` driver).
class DatabaseScoutEngine extends ScoutEngine {
  final DatabaseConnection connection;
  final Map<String, List<String>> _searchableColumns = {};

  DatabaseScoutEngine(this.connection);

  void registerColumns(String table, List<String> columns) {
    _searchableColumns[table] = columns;
  }

  @override
  void update(List<Model> models) {
    for (final m in models) {
      final cols = m is Searchable
          ? m.toSearchableArray().keys.where((k) => k != 'id').toList()
          : const <String>[];
      if (cols.isNotEmpty) {
        _searchableColumns[m.table] = cols;
      }
    }
  }

  @override
  void delete(List<Model> models) {}

  @override
  Future<Map<String, dynamic>> search(ScoutQuery query) async {
    final q = connection.table(query.indexName);
    query.wheres.forEach((k, v) => q.where(k, v));

    final rows = (await q.getAsync()).all();
    final needle = query.query.trim().toLowerCase();
    final cols = _searchableColumns[query.indexName];

    var matched = rows.where((row) {
      if (needle.isEmpty) return true;
      final keysToCheck = cols ?? row.keys;
      return keysToCheck.any((k) =>
          row[k] != null && row[k].toString().toLowerCase().contains(needle));
    }).toList();

    final total = matched.length;
    if (query.limit != null && matched.length > query.limit!) {
      matched = matched.sublist(0, query.limit!);
    }
    return {'hits': matched, 'total': total};
  }

  @override
  Future<Map<String, dynamic>> paginate(
      ScoutQuery query, int perPage, int page) async {
    final full = await search(query);
    final hits = (full['hits'] as List).cast<Map<String, dynamic>>();
    final offset = (page - 1) * perPage;
    final slice = offset >= hits.length
        ? const <Map<String, dynamic>>[]
        : hits.sublist(offset, (offset + perPage).clamp(0, hits.length));
    return {'hits': slice, 'total': full['total']};
  }

  @override
  List<dynamic> mapIds(Map<String, dynamic> results) =>
      (results['hits'] as List).map((h) => (h as Map)['id']).toList();

  @override
  List<T> map<T extends Model>(
      Map<String, dynamic> results, T Function() modelFactory) {
    final hits = (results['hits'] as List).cast<Map<String, dynamic>>();
    return hits.map((row) => modelFactory()..hydrateFromRow(row)).toList();
  }

  @override
  void flush(Model sampleModel) {}
}

/// Meilisearch HTTP Scout Engine (`meilisearch` driver).
class MeilisearchEngine extends ScoutEngine {
  final String host;
  final String? apiKey;
  final HttpClientManager http;

  MeilisearchEngine({
    required this.host,
    this.apiKey,
    HttpClientManager? http,
  }) : http = http ?? HttpClientManager();

  PendingHttpRequest _client() {
    final req = http.withHeaders({'Accept': 'application/json'});
    if (apiKey != null && apiKey!.isNotEmpty) {
      req.withToken(apiKey!);
    }
    return req;
  }

  @override
  Future<void> update(List<Model> models) async {
    if (models.isEmpty) return;
    final first = models.first;
    final index = first is Searchable ? first.searchableAs() : first.table;
    final docs = models
        .map((m) => m is Searchable ? m.toSearchableArray() : m.toArray())
        .toList();
    await _client().post('$host/indexes/$index/documents', {'documents': docs});
  }

  @override
  Future<void> delete(List<Model> models) async {
    if (models.isEmpty) return;
    final first = models.first;
    final index = first is Searchable ? first.searchableAs() : first.table;
    final ids = models.map((m) => m.id).whereType<Object>().toList();
    await _client().post('$host/indexes/$index/documents/delete-batch', {'ids': ids});
  }

  @override
  Future<Map<String, dynamic>> search(ScoutQuery query) async {
    final resp = await _client().post('$host/indexes/${query.indexName}/search', {
      'q': query.query,
      if (query.limit != null) 'limit': query.limit,
    });
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    return {
      'hits': decoded['hits'] ?? const [],
      'total': decoded['estimatedTotalHits'] ?? (decoded['hits'] as List?)?.length ?? 0,
    };
  }

  @override
  Future<Map<String, dynamic>> paginate(
      ScoutQuery query, int perPage, int page) async {
    final resp = await _client().post('$host/indexes/${query.indexName}/search', {
      'q': query.query,
      'hitsPerPage': perPage,
      'page': page,
    });
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    return {
      'hits': decoded['hits'] ?? const [],
      'total': decoded['totalHits'] ?? decoded['estimatedTotalHits'] ?? 0,
    };
  }

  @override
  List<dynamic> mapIds(Map<String, dynamic> results) =>
      (results['hits'] as List).map((h) => (h as Map)['id']).toList();

  @override
  List<T> map<T extends Model>(
      Map<String, dynamic> results, T Function() modelFactory) {
    final hits = (results['hits'] as List).cast<Map<String, dynamic>>();
    return hits.map((row) => modelFactory()..hydrateFromRow(row)).toList();
  }

  @override
  Future<void> flush(Model sampleModel) async {
    final index =
        sampleModel is Searchable ? sampleModel.searchableAs() : sampleModel.table;
    await _client().delete('$host/indexes/$index/documents');
  }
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
