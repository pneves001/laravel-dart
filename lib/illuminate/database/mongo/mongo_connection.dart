part of '../mongodb.dart';

/// MongoDB Database Connection (`mongodb` driver) backed by `package:mongo_dart`.
class MongoDbConnection extends AsyncNetworkDatabaseConnection {
  mongo.Db? _db;

  MongoDbConnection(super.config);

  @override
  String get driverName => 'mongodb';

  @override
  int get defaultPort => 27017;

  @override
  QueryGrammar get queryGrammar => const MongoGrammar();

  @override
  SchemaGrammar get schemaGrammar => const MongoSchemaGrammar();

  /// Build a MongoDB URI from config map (or return configured `dsn`/`url`).
  String buildConnectionUri() {
    final dsn = config['dsn']?.toString() ?? config['url']?.toString();
    if (dsn != null && dsn.isNotEmpty) {
      return dsn;
    }

    final scheme = config['srv'] == true ? 'mongodb+srv' : 'mongodb';
    final auth = username.isNotEmpty
        ? '${Uri.encodeComponent(username)}:${Uri.encodeComponent(password)}@'
        : '';
    final portPart = scheme == 'mongodb+srv' ? '' : ':$port';
    final dbName = databaseName.isEmpty ? 'laravel' : databaseName;
    final params = <String, String>{};
    if (config['auth_database'] != null &&
        config['auth_database'].toString().isNotEmpty) {
      params['authSource'] = config['auth_database'].toString();
    }
    if (config['tls'] == true || config['ssl'] == true) {
      params['tls'] = 'true';
    }
    final query = params.isEmpty
        ? ''
        : '?${params.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
    return '$scheme://$auth$host$portPart/$dbName$query';
  }

  Future<mongo.Db> ensureOpen() async {
    if (_db != null && _db!.isConnected) return _db!;
    final uri = buildConnectionUri();
    final db = await mongo.Db.create(uri);
    await db.open();
    _db = db;
    return db;
  }

  @override
  Future<void> connect() async {
    await ensureOpen();
  }

  /// Access a raw `mongo_dart` [mongo.DbCollection].
  Future<mongo.DbCollection> rawCollection(String name) async {
    final db = await ensureOpen();
    return db.collection(name);
  }

  @override
  QueryBuilder table(String tableName) => MongoQueryBuilder(this, tableName);

  @override
  SchemaBuilder get schema => MongoSchemaBuilder(this);

  /// Run an aggregation pipeline on [collectionName].
  Future<List<Map<String, dynamic>>> aggregate(
    String collectionName,
    List<Map<String, Object>> pipeline,
  ) async {
    final col = await rawCollection(collectionName);
    return col.aggregateToStream(pipeline).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> selectAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    // Allows passing JSON-encoded MongoQuerySpec to selectAsync directly
    final spec = jsonDecode(sql) as Map<String, dynamic>;
    final col = await rawCollection(spec['collection'] as String);
    final filter = (spec['filter'] as Map<String, dynamic>?) ?? const {};
    var selector = mongo.SelectorBuilder()..raw(filter);
    final sort = spec['sort'] as Map<String, dynamic>?;
    if (sort != null && sort.isNotEmpty) {
      for (final e in sort.entries) {
        selector = selector.sortBy(e.key, descending: e.value == -1);
      }
    }
    final limit = spec['limit'] as int?;
    if (limit != null) selector = selector.limit(limit);
    final skip = spec['skip'] as int?;
    if (skip != null) selector = selector.skip(skip);

    final docs = await col.find(selector).toList();
    return docs.map(_normalizeDoc).toList();
  }

  @override
  Future<int> insertAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final payload = jsonDecode(sql) as Map<String, dynamic>;
    final col = await rawCollection(payload['collection'] as String);
    final doc = Map<String, dynamic>.from(payload['document'] as Map);
    await col.insertOne(doc);
    return 1;
  }

  @override
  Future<int> updateAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final payload = jsonDecode(sql) as Map<String, dynamic>;
    final col = await rawCollection(payload['collection'] as String);
    final filter = (payload['filter'] as Map<String, dynamic>?) ?? const {};
    final updates = (payload['update'] as Map<String, dynamic>?) ?? const {};
    final res = await col.updateMany(filter, {r'$set': updates});
    return res.nModified;
  }

  @override
  Future<int> deleteAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final payload = jsonDecode(sql) as Map<String, dynamic>;
    final col = await rawCollection(payload['collection'] as String);
    final filter = (payload['filter'] as Map<String, dynamic>?) ?? const {};
    final res = await col.deleteMany(filter);
    return res.nRemoved;
  }

  @override
  Future<void> statementAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
  }

  @override
  Future<T> transactionAsync<T>(FutureOr<T> Function() action) async {
    return await action();
  }

  @override
  Future<void> closeAsync() async {
    await _db?.close();
    _db = null;
  }

  static Map<String, dynamic> _normalizeDoc(Map<String, dynamic> doc) {
    final out = <String, dynamic>{};
    doc.forEach((k, v) {
      if (k == '_id' && v is mongo.ObjectId) {
        out['_id'] = v.oid;
        out.putIfAbsent('id', () => v.oid);
      } else {
        out[k] = v;
      }
    });
    return out;
  }
}
