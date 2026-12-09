part of '../scout.dart';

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
