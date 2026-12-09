part of '../scout.dart';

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
