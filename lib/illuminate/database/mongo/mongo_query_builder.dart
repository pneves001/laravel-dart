part of '../mongodb.dart';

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
