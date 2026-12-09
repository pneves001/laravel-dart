part of '../scout.dart';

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
