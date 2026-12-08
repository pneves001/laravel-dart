/// MongoDB driver, QueryBuilder, SchemaBuilder, and Grammars (`mongodb` driver) backed by `package:mongo_dart`.
library;

import 'dart:async';
import 'dart:convert';

import 'package:mongo_dart/mongo_dart.dart' as mongo;

import '../collections/collection.dart';
import 'database.dart';

/// Represents a compiled MongoDB query filter, projection, sort, limit, and skip.
class MongoQuerySpec {
  final String collection;
  final Map<String, dynamic> filter;
  final Map<String, dynamic> projection;
  final Map<String, dynamic> sort;
  final int? limit;
  final int? skip;

  const MongoQuerySpec({
    required this.collection,
    this.filter = const {},
    this.projection = const {},
    this.sort = const {},
    this.limit,
    this.skip,
  });

  Map<String, dynamic> toMap() => {
        'collection': collection,
        'filter': filter,
        if (projection.isNotEmpty) 'projection': projection,
        if (sort.isNotEmpty) 'sort': sort,
        if (limit != null) 'limit': limit,
        if (skip != null) 'skip': skip,
      };

  String toJson() => jsonEncode(toMap());
}

/// MongoDB Query Grammar (`MongoDB\Laravel\Query\Grammar` equivalent).
class MongoGrammar extends QueryGrammar {
  const MongoGrammar();

  @override
  String get driverName => 'mongodb';

  @override
  String wrapSegment(String segment) => segment;
}

/// MongoDB Schema Grammar.
class MongoSchemaGrammar extends SchemaGrammar {
  const MongoSchemaGrammar();

  @override
  QueryGrammar get queryGrammar => const MongoGrammar();

  @override
  String compileCreate(
    String table,
    List<ColumnSpec> columns,
    List<List<String>> compositeIndexes,
  ) =>
      'db.createCollection("$table")';

  @override
  String compileColumn(ColumnSpec col) => col.name;

  @override
  String compileDropIfExists(String table) => 'db.getCollection("$table").drop()';

  @override
  String compileTableExists(String table) =>
      'db.getCollectionInfos({name: "$table"})';

  @override
  String compileColumnListing(String table) => 'db.getCollection("$table").findOne()';
}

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

/// MongoDB-aware QueryBuilder translating Laravel fluent queries into MongoDB MQL selectors.
class MongoQueryBuilder extends QueryBuilder {
  final MongoDbConnection mongoConn;

  List<String> _mColumns = ['*'];
  final List<({String boolean, Map<String, dynamic> condition})> _mWheres = [];
  final Map<String, int> _mOrders = {};
  int? _mLimit;
  int? _mOffset;

  MongoQueryBuilder(this.mongoConn, String collectionName)
      : super(mongoConn, collectionName);

  @override
  MongoQueryBuilder select([List<Object> columns = const ['*']]) {
    _mColumns = columns.map((c) => c.toString()).toList();
    return this;
  }

  @override
  MongoQueryBuilder where(String column, [dynamic operatorOrValue, dynamic value]) {
    final field = column == 'id' ? '_id' : column;
    final cond = _translateComparison(field, operatorOrValue, value);
    _mWheres.add((boolean: 'AND', condition: cond));
    return this;
  }

  @override
  MongoQueryBuilder orWhere(String column,
      [dynamic operatorOrValue, dynamic value]) {
    final field = column == 'id' ? '_id' : column;
    final cond = _translateComparison(field, operatorOrValue, value);
    _mWheres.add((boolean: 'OR', condition: cond));
    return this;
  }

  @override
  MongoQueryBuilder whereIn(String column, List<Object?> values) {
    final field = column == 'id' ? '_id' : column;
    _mWheres.add((
      boolean: 'AND',
      condition: {
        field: {r'$in': values.map((v) => _coerceId(field, v)).toList()},
      },
    ));
    return this;
  }

  @override
  MongoQueryBuilder whereNull(String column) {
    _mWheres.add((boolean: 'AND', condition: {column: null}));
    return this;
  }

  @override
  MongoQueryBuilder whereNotNull(String column) {
    _mWheres.add((
      boolean: 'AND',
      condition: {
        column: {r'$ne': null},
      },
    ));
    return this;
  }

  @override
  MongoQueryBuilder orderBy(String column, [String direction = 'asc']) {
    _mOrders[column == 'id' ? '_id' : column] =
        direction.toLowerCase() == 'desc' ? -1 : 1;
    return this;
  }

  @override
  MongoQueryBuilder limit(int value) {
    _mLimit = value;
    return this;
  }

  @override
  MongoQueryBuilder offset(int value) {
    _mOffset = value;
    return this;
  }

  Map<String, dynamic> _translateComparison(
      String field, dynamic opOrVal, dynamic val) {
    if (val == null &&
        opOrVal != '=' &&
        opOrVal != '!=' &&
        opOrVal != '<>' &&
        opOrVal != '<' &&
        opOrVal != '>' &&
        opOrVal != '<=' &&
        opOrVal != '>=' &&
        opOrVal != 'like' &&
        opOrVal != 'LIKE') {
      return {field: _coerceId(field, opOrVal)};
    }

    final op = opOrVal.toString().toLowerCase();
    switch (op) {
      case '=':
        return {field: _coerceId(field, val)};
      case '!=':
      case '<>':
        return {
          field: {r'$ne': _coerceId(field, val)}
        };
      case '>':
        return {
          field: {r'$gt': val}
        };
      case '>=':
        return {
          field: {r'$gte': val}
        };
      case '<':
        return {
          field: {r'$lt': val}
        };
      case '<=':
        return {
          field: {r'$lte': val}
        };
      case 'like':
        final escaped = RegExp.escape(val.toString());
        final pattern = escaped.replaceAll('%', '.*').replaceAll('_', '.');
        return {
          field: {r'$regex': '^$pattern\$', r'$options': 'i'}
        };
      default:
        return {field: val};
    }
  }

  static dynamic _coerceId(String field, dynamic val) {
    if (field == '_id' && val is String && mongo.ObjectId.isValidHexId(val)) {
      return mongo.ObjectId.fromHexString(val);
    }
    return val;
  }

  /// Compile the fluent query into a [MongoQuerySpec].
  MongoQuerySpec toMongoQuery() {
    Map<String, dynamic> filter = {};
    if (_mWheres.isNotEmpty) {
      final hasOr = _mWheres.any((w) => w.boolean == 'OR');
      if (!hasOr) {
        if (_mWheres.length == 1) {
          filter = Map<String, dynamic>.from(_mWheres.first.condition);
        } else {
          filter = {
            r'$and': _mWheres.map((w) => w.condition).toList(),
          };
        }
      } else {
        filter = {
          r'$or': _mWheres.map((w) => w.condition).toList(),
        };
      }
    }

    final projection = <String, dynamic>{};
    if (!(_mColumns.length == 1 && _mColumns.first == '*')) {
      for (final c in _mColumns) {
        projection[c == 'id' ? '_id' : c] = 1;
      }
    }

    return MongoQuerySpec(
      collection: tableName,
      filter: filter,
      projection: projection,
      sort: Map<String, dynamic>.from(_mOrders),
      limit: _mLimit,
      skip: _mOffset,
    );
  }

  @override
  ({String sql, List<Object?> bindings}) toSql() {
    return (sql: toMongoQuery().toJson(), bindings: const []);
  }

  @override
  Future<Collection<Map<String, dynamic>>> getAsync() async {
    final spec = toMongoQuery();
    mongoConn.recordQuery(spec.toJson(), const []);
    final col = await mongoConn.rawCollection(tableName);
    var selector = mongo.SelectorBuilder()..raw(spec.filter);
    if (spec.sort.isNotEmpty) {
      spec.sort.forEach((k, v) {
        selector = selector.sortBy(k, descending: v == -1);
      });
    }
    if (spec.limit != null) selector = selector.limit(spec.limit!);
    if (spec.skip != null) selector = selector.skip(spec.skip!);
    if (spec.projection.isNotEmpty) {
      selector = selector.fields(spec.projection.keys.toList());
    }
    final docs = await col.find(selector).toList();
    return Collection(docs.map(MongoDbConnection._normalizeDoc).toList());
  }

  @override
  Future<int> countAsync([String column = '*']) async {
    final spec = toMongoQuery();
    mongoConn.recordQuery(spec.toJson(), const []);
    final col = await mongoConn.rawCollection(tableName);
    return col.count(spec.filter);
  }

  @override
  Future<int> insertAsync(Map<String, dynamic> values) async {
    final doc = Map<String, dynamic>.from(values);
    mongoConn.recordQuery(
        jsonEncode({'collection': tableName, 'insert': doc}), const []);
    final col = await mongoConn.rawCollection(tableName);
    await col.insertOne(doc);
    return 1;
  }

  @override
  Future<int> updateAsync(Map<String, dynamic> values) async {
    final spec = toMongoQuery();
    mongoConn.recordQuery(
        jsonEncode({'collection': tableName, 'filter': spec.filter, 'set': values}),
        const []);
    final col = await mongoConn.rawCollection(tableName);
    final res = await col.updateMany(spec.filter, {r'$set': values});
    return res.nModified;
  }

  @override
  Future<int> deleteAsync() async {
    final spec = toMongoQuery();
    mongoConn.recordQuery(
        jsonEncode({'collection': tableName, 'delete': spec.filter}), const []);
    final col = await mongoConn.rawCollection(tableName);
    final res = await col.deleteMany(spec.filter);
    return res.nRemoved;
  }

  @override
  Future<void> truncateAsync() async {
    final col = await mongoConn.rawCollection(tableName);
    await col.deleteMany(<String, dynamic>{});
  }
}

/// MongoDB SchemaBuilder creating collections & indexes from Laravel `Blueprint`.
class MongoSchemaBuilder extends SchemaBuilder {
  final MongoDbConnection mongoConn;

  MongoSchemaBuilder(this.mongoConn) : super(mongoConn);

  @override
  Future<void> createAsync(
      String table, void Function(Blueprint table) callback) async {
    final blueprint = Blueprint(table);
    callback(blueprint);
    final db = await mongoConn.ensureOpen();
    final existing = await db.getCollectionNames();
    if (!existing.contains(table)) {
      await db.createCollection(table);
    }

    for (final col in blueprint.columns) {
      if (col.isUnique) {
        await db.createIndex(table, keys: {col.name: 1}, unique: true);
      } else if (col.hasIndex) {
        await db.createIndex(table, keys: {col.name: 1});
      }
    }
    for (final cols in blueprint.compositeIndexes) {
      await db.createIndex(
        table,
        keys: {for (final c in cols) c: 1},
      );
    }
  }

  @override
  Future<void> dropIfExistsAsync(String table) async {
    final db = await mongoConn.ensureOpen();
    await db.dropCollection(table);
  }

  @override
  Future<bool> hasTableAsync(String table) async {
    final db = await mongoConn.ensureOpen();
    final names = await db.getCollectionNames();
    return names.contains(table);
  }

  @override
  Future<bool> hasColumnAsync(String table, String column) async {
    final col = await mongoConn.rawCollection(table);
    final doc = await col.findOne();
    return doc != null && doc.containsKey(column);
  }
}
