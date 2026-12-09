part of '../database.dart';

/// Fluent SQL Query Builder (`Illuminate\Database\Query\Builder`).
class QueryBuilder {
  final DatabaseConnection connection;
  final String tableName;

  List<Object> _columns = ['*'];
  static const Set<String> _allowedOperators = {
    '=',
    '!=',
    '<>',
    '<',
    '>',
    '<=',
    '>=',
    'like',
    'not like',
  };
  bool _distinct = false;
  final List<({String boolean, String clause, List<Object?> bindings})> _wheres =
      [];
  final List<String> _joins = [];
  final List<String> _orders = [];
  final List<String> _groups = [];
  int? _limit;
  int? _offset;

  QueryBuilder(this.connection, this.tableName);

  QueryGrammar get _grammar => connection.queryGrammar;

  QueryBuilder select([List<Object> columns = const ['*']]) {
    _columns = List<Object>.from(columns);
    return this;
  }

  QueryBuilder distinct() {
    _distinct = true;
    return this;
  }

  static String _validateOperator(Object op) {
    final normalized = op.toString().trim().toLowerCase();
    if (!_allowedOperators.contains(normalized)) {
      throw ArgumentError('Illegal SQL operator [$op].');
    }
    return normalized == 'like'
        ? 'LIKE'
        : (normalized == 'not like' ? 'NOT LIKE' : normalized);
  }

  QueryBuilder where(String column, [dynamic operatorOrValue, dynamic value]) {
    final wrapped = _grammar.wrap(column);
    if (value == null &&
        operatorOrValue != '=' &&
        operatorOrValue != '!=' &&
        operatorOrValue != '<>' &&
        operatorOrValue != '<' &&
        operatorOrValue != '>' &&
        operatorOrValue != '<=' &&
        operatorOrValue != '>=' &&
        operatorOrValue != 'like' &&
        operatorOrValue != 'LIKE' &&
        operatorOrValue != 'not like' &&
        operatorOrValue != 'NOT LIKE') {
      return _addWhere('AND', '$wrapped = ?', [operatorOrValue]);
    }
    final op = _validateOperator((operatorOrValue ?? '=').toString());
    return _addWhere('AND', '$wrapped $op ?', [value]);
  }

  QueryBuilder orWhere(String column, [dynamic operatorOrValue, dynamic value]) {
    final wrapped = _grammar.wrap(column);
    if (value == null &&
        operatorOrValue != '=' &&
        operatorOrValue != '!=' &&
        operatorOrValue != '<>' &&
        operatorOrValue != '<' &&
        operatorOrValue != '>' &&
        operatorOrValue != '<=' &&
        operatorOrValue != '>=' &&
        operatorOrValue != 'like' &&
        operatorOrValue != 'LIKE') {
      return _addWhere('OR', '$wrapped = ?', [operatorOrValue]);
    }
    final op = _validateOperator((operatorOrValue ?? '=').toString());
    return _addWhere('OR', '$wrapped $op ?', [value]);
  }

  QueryBuilder whereIn(String column, List<Object?> values) {
    if (values.isEmpty) {
      return _addWhere('AND', '1 = 0', const []);
    }
    final wrapped = _grammar.wrap(column);
    final placeholders = List.filled(values.length, '?').join(', ');
    return _addWhere('AND', '$wrapped IN ($placeholders)', values);
  }

  QueryBuilder whereNull(String column) =>
      _addWhere('AND', '${_grammar.wrap(column)} IS NULL', const []);

  QueryBuilder whereNotNull(String column) =>
      _addWhere('AND', '${_grammar.wrap(column)} IS NOT NULL', const []);

  QueryBuilder join(
      String table, String first, String operator, String second) {
    final op = _validateOperator(operator);
    _joins.add(
        'INNER JOIN ${_grammar.wrap(table)} ON ${_grammar.wrap(first)} $op ${_grammar.wrap(second)}');
    return this;
  }

  QueryBuilder leftJoin(
      String table, String first, String operator, String second) {
    final op = _validateOperator(operator);
    _joins.add(
        'LEFT JOIN ${_grammar.wrap(table)} ON ${_grammar.wrap(first)} $op ${_grammar.wrap(second)}');
    return this;
  }

  QueryBuilder orderBy(String column, [String direction = 'asc']) {
    final dir = direction.toUpperCase() == 'DESC' ? 'DESC' : 'ASC';
    _orders.add('${_grammar.wrap(column)} $dir');
    return this;
  }

  QueryBuilder latest([String column = 'created_at']) =>
      orderBy(column, 'desc');
  QueryBuilder oldest([String column = 'created_at']) =>
      orderBy(column, 'asc');

  QueryBuilder groupBy(List<String> columns) {
    _groups.addAll(columns);
    return this;
  }

  QueryBuilder limit(int value) {
    _limit = value;
    return this;
  }

  QueryBuilder take(int value) => limit(value);

  QueryBuilder offset(int value) {
    _offset = value;
    return this;
  }

  QueryBuilder skip(int value) => offset(value);

  QueryBuilder _addWhere(
      String boolean, String clause, List<Object?> bindings) {
    _wheres.add((boolean: boolean, clause: clause, bindings: bindings));
    return this;
  }

  ({String sql, List<Object?> bindings}) toSql() {
    final bindings = <Object?>[];
    final whereClauses = <({String boolean, String clause})>[];
    for (final w in _wheres) {
      whereClauses.add((boolean: w.boolean, clause: w.clause));
      bindings.addAll(w.bindings);
    }

    final sql = _grammar.compileSelect(
      table: tableName,
      columns: _columns,
      distinct: _distinct,
      joins: _joins,
      wheres: whereClauses,
      groups: _groups,
      orders: _orders,
      limit: _limit,
      offset: _offset,
    );
    return (sql: sql, bindings: bindings);
  }

  // ---- Synchronous execution ----

  Collection<Map<String, dynamic>> get() {
    final compiled = toSql();
    return Collection(connection.select(compiled.sql, compiled.bindings));
  }

  Map<String, dynamic>? first() {
    limit(1);
    final rows = get();
    return rows.isEmpty ? null : rows.first;
  }

  Map<String, dynamic>? find(dynamic id, [String idColumn = 'id']) =>
      where(idColumn, id).first();

  dynamic value(String column) {
    select([column]);
    final row = first();
    return row?[column];
  }

  List<dynamic> pluck(String column) =>
      get().map((row) => row[column]).toList();

  bool exists() => count() > 0;

  int count([String column = '*']) {
    final savedCols = _columns;
    final wrappedCol = column == '*' ? '*' : _grammar.wrap(column);
    _columns = [SqlExpression('COUNT($wrappedCol) AS aggregate')];
    final compiled = toSql();
    _columns = savedCols;
    final row = connection.selectOne(compiled.sql, compiled.bindings);
    return (row?['aggregate'] as num?)?.toInt() ?? 0;
  }

  LengthAwarePaginator<Map<String, dynamic>> paginate({
    int perPage = 15,
    int page = 1,
    String path = '/',
  }) {
    final currentPage = page < 1 ? 1 : page;
    final total = count();
    final rows = offset((currentPage - 1) * perPage).limit(perPage).get().all();
    return LengthAwarePaginator<Map<String, dynamic>>(
      rows,
      total: total,
      perPage: perPage,
      currentPage: currentPage,
      path: path,
    );
  }

  int insert(Map<String, dynamic> values) {
    final cols = values.keys.toList();
    final sql = _grammar.compileInsert(tableName, cols);
    return connection.insert(sql, values.values.map(_normalizeBinding).toList());
  }

  int update(Map<String, dynamic> values) {
    final bindings = <Object?>[];
    final cols = values.keys.toList();
    for (final v in values.values) {
      bindings.add(_normalizeBinding(v));
    }
    final whereClauses = <({String boolean, String clause})>[];
    for (final w in _wheres) {
      whereClauses.add((boolean: w.boolean, clause: w.clause));
      bindings.addAll(w.bindings);
    }
    final sql = _grammar.compileUpdate(tableName, cols, whereClauses);
    return connection.update(sql, bindings);
  }

  int delete() {
    final bindings = <Object?>[];
    final whereClauses = <({String boolean, String clause})>[];
    for (final w in _wheres) {
      whereClauses.add((boolean: w.boolean, clause: w.clause));
      bindings.addAll(w.bindings);
    }
    final sql = _grammar.compileDelete(tableName, whereClauses);
    return connection.delete(sql, bindings);
  }

  void truncate() => connection.statement(_grammar.compileTruncate(tableName));

  // ---- Asynchronous execution (all database drivers) ----

  Future<Collection<Map<String, dynamic>>> getAsync() async {
    final compiled = toSql();
    return Collection(
        await connection.selectAsync(compiled.sql, compiled.bindings));
  }

  Future<Map<String, dynamic>?> firstAsync() async {
    limit(1);
    final rows = await getAsync();
    return rows.isEmpty ? null : rows.first;
  }

  Future<Map<String, dynamic>?> findAsync(dynamic id,
          [String idColumn = 'id']) =>
      where(idColumn, id).firstAsync();

  Future<int> countAsync([String column = '*']) async {
    final savedCols = _columns;
    final wrappedCol = column == '*' ? '*' : _grammar.wrap(column);
    _columns = [SqlExpression('COUNT($wrappedCol) AS aggregate')];
    final compiled = toSql();
    _columns = savedCols;
    final row = await connection.selectOneAsync(compiled.sql, compiled.bindings);
    return (row?['aggregate'] as num?)?.toInt() ?? 0;
  }

  Future<bool> existsAsync() async => (await countAsync()) > 0;

  Future<int> insertAsync(Map<String, dynamic> values) {
    final cols = values.keys.toList();
    final sql = _grammar.compileInsert(tableName, cols);
    return connection.insertAsync(
        sql, values.values.map(_normalizeBinding).toList());
  }

  Future<int> updateAsync(Map<String, dynamic> values) {
    final bindings = <Object?>[];
    final cols = values.keys.toList();
    for (final v in values.values) {
      bindings.add(_normalizeBinding(v));
    }
    final whereClauses = <({String boolean, String clause})>[];
    for (final w in _wheres) {
      whereClauses.add((boolean: w.boolean, clause: w.clause));
      bindings.addAll(w.bindings);
    }
    final sql = _grammar.compileUpdate(tableName, cols, whereClauses);
    return connection.updateAsync(sql, bindings);
  }

  Future<int> deleteAsync() {
    final bindings = <Object?>[];
    final whereClauses = <({String boolean, String clause})>[];
    for (final w in _wheres) {
      whereClauses.add((boolean: w.boolean, clause: w.clause));
      bindings.addAll(w.bindings);
    }
    final sql = _grammar.compileDelete(tableName, whereClauses);
    return connection.deleteAsync(sql, bindings);
  }

  Future<void> truncateAsync() =>
      connection.statementAsync(_grammar.compileTruncate(tableName));

  static Object? _normalizeBinding(dynamic val) {
    if (val is DateTime) return val.toIso8601String();
    if (val is bool) return val ? 1 : 0;
    return val;
  }
}

/// Validation presence verifier backed by DatabaseConnection.
class DatabasePresenceVerifier implements PresenceVerifier {
  final DatabaseConnection connection;
  DatabasePresenceVerifier(this.connection);

  @override
  FutureOr<int> getCount(String collection, String column, dynamic value,
      [dynamic excludeId, String? idColumn]) {
    final q = connection.table(collection).where(column, value);
    if (excludeId != null) {
      q.where(idColumn ?? 'id', '!=', excludeId);
    }
    return q.countAsync();
  }
}
