/// Illuminate\Database ported to Dart:
/// DatabaseManager, DatabaseConnection, SqliteConnection, QueryBuilder, Schema & Blueprint,
/// Migration & Migrator, Seeder, Factory, and Eloquent ORM (Model, EloquentBuilder, Relations).
library;

import 'dart:async';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart' as sq;

import '../collections/collection.dart';
import '../contracts/contracts.dart';
import '../pagination/pagination.dart';
import '../support/support.dart';
import '../validation/validation.dart';
import 'connections.dart';
import 'grammars.dart';

export 'connections.dart';
export 'grammars.dart';
export 'mongodb.dart';

/// Database connection interface (`Illuminate\Database\ConnectionInterface`).
///
/// Supports both synchronous operations (for embedded drivers like SQLite) and
/// asynchronous operations (for network drivers like MySQL, MariaDB, PostgreSQL,
/// and SQL Server).
abstract class DatabaseConnection {
  String get driverName;
  String get databaseName;

  QueryGrammar get queryGrammar => const SQLiteGrammar();
  SchemaGrammar get schemaGrammar => const SQLiteSchemaGrammar();

  final List<({String sql, List<Object?> bindings})> queryLog = [];
  bool loggingEnabled = false;

  void enableQueryLog() => loggingEnabled = true;
  void disableQueryLog() => loggingEnabled = false;
  List<({String sql, List<Object?> bindings})> getQueryLog() =>
      List.unmodifiable(queryLog);
  void flushQueryLog() => queryLog.clear();

  void recordQuery(String sql, List<Object?> bindings) {
    if (loggingEnabled) {
      queryLog.add((sql: sql, bindings: List<Object?>.from(bindings)));
    }
  }

  /// Synchronous execution (supported by embedded drivers such as SQLite).
  List<Map<String, dynamic>> select(String sql,
      [List<Object?> bindings = const []]);
  Map<String, dynamic>? selectOne(String sql,
      [List<Object?> bindings = const []]) {
    final rows = select(sql, bindings);
    return rows.isEmpty ? null : rows.first;
  }

  int insert(String sql, [List<Object?> bindings = const []]);
  int update(String sql, [List<Object?> bindings = const []]);
  int delete(String sql, [List<Object?> bindings = const []]);
  void statement(String sql, [List<Object?> bindings = const []]);
  T transaction<T>(T Function() action);

  /// Asynchronous execution (supported by all drivers including MySQL, MariaDB, PostgreSQL, SQL Server).
  Future<void> connect() async {}

  Future<List<Map<String, dynamic>>> selectAsync(String sql,
          [List<Object?> bindings = const []]) async =>
      select(sql, bindings);

  Future<Map<String, dynamic>?> selectOneAsync(String sql,
      [List<Object?> bindings = const []]) async {
    final rows = await selectAsync(sql, bindings);
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> insertAsync(String sql, [List<Object?> bindings = const []]) async =>
      insert(sql, bindings);

  Future<int> updateAsync(String sql, [List<Object?> bindings = const []]) async =>
      update(sql, bindings);

  Future<int> deleteAsync(String sql, [List<Object?> bindings = const []]) async =>
      delete(sql, bindings);

  Future<void> statementAsync(String sql,
          [List<Object?> bindings = const []]) async =>
      statement(sql, bindings);

  Future<T> transactionAsync<T>(FutureOr<T> Function() action) async =>
      transaction(() => action() as T);

  QueryBuilder table(String tableName) => QueryBuilder(this, tableName);
  SchemaBuilder get schema => SchemaBuilder(this);

  void close();
  Future<void> closeAsync() async => close();
}

/// SQLite connection backed by `package:sqlite3`.
class SqliteConnection extends DatabaseConnection {
  final sq.Database db;
  @override
  final String databaseName;

  SqliteConnection._(this.db, this.databaseName);

  factory SqliteConnection.open(String path, {bool foreignKeys = true}) {
    if (path != ':memory:') {
      final file = File(path);
      file.parent.createSync(recursive: true);
    }
    final db =
        path == ':memory:' ? sq.sqlite3.openInMemory() : sq.sqlite3.open(path);
    if (foreignKeys) {
      db.execute('PRAGMA foreign_keys = ON;');
    }
    return SqliteConnection._(db, path);
  }

  factory SqliteConnection.inMemory() => SqliteConnection.open(':memory:');

  @override
  String get driverName => 'sqlite';

  @override
  QueryGrammar get queryGrammar => const SQLiteGrammar();

  @override
  SchemaGrammar get schemaGrammar => const SQLiteSchemaGrammar();

  @override
  List<Map<String, dynamic>> select(String sql,
      [List<Object?> bindings = const []]) {
    recordQuery(sql, bindings);
    final result = db.select(sql, bindings);
    return result.map((row) {
      final map = <String, dynamic>{};
      for (final col in result.columnNames) {
        map[col] = row[col];
      }
      return map;
    }).toList();
  }

  @override
  int insert(String sql, [List<Object?> bindings = const []]) {
    recordQuery(sql, bindings);
    db.execute(sql, bindings);
    return db.lastInsertRowId;
  }

  @override
  int update(String sql, [List<Object?> bindings = const []]) {
    recordQuery(sql, bindings);
    db.execute(sql, bindings);
    return db.updatedRows;
  }

  @override
  int delete(String sql, [List<Object?> bindings = const []]) {
    recordQuery(sql, bindings);
    db.execute(sql, bindings);
    return db.updatedRows;
  }

  @override
  void statement(String sql, [List<Object?> bindings = const []]) {
    recordQuery(sql, bindings);
    db.execute(sql, bindings);
  }

  @override
  T transaction<T>(T Function() action) {
    statement('BEGIN TRANSACTION');
    try {
      final res = action();
      statement('COMMIT');
      return res;
    } catch (e) {
      statement('ROLLBACK');
      rethrow;
    }
  }

  @override
  void close() => db.dispose();
}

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

/// Column definition for `Blueprint` (`Illuminate\Database\Schema\ColumnDefinition`).
class ColumnDefinition {
  final String name;
  final String kind;
  final int? length;
  bool isPrimary = false;
  bool isAutoIncrement = false;
  bool isNullable = false;
  bool isUnique = false;
  bool hasIndex = false;
  dynamic defaultValue;
  bool useCurrentTimestamp = false;

  ColumnDefinition(this.name, this.kind, {this.length});

  ColumnDefinition nullable([bool value = true]) {
    isNullable = value;
    return this;
  }

  ColumnDefinition unique() {
    isUnique = true;
    return this;
  }

  ColumnDefinition index() {
    hasIndex = true;
    return this;
  }

  ColumnDefinition primary() {
    isPrimary = true;
    return this;
  }

  ColumnDefinition defaultTo(dynamic val) {
    defaultValue = val;
    return this;
  }

  ColumnDefinition useCurrent() {
    useCurrentTimestamp = true;
    return this;
  }

  ColumnSpec toSpec() => ColumnSpec(
        name: name,
        kind: kind,
        length: length,
        isPrimary: isPrimary,
        isAutoIncrement: isAutoIncrement,
        isNullable: isNullable,
        isUnique: isUnique,
        hasIndex: hasIndex,
        defaultValue: defaultValue,
        useCurrentTimestamp: useCurrentTimestamp,
      );

  String toSql([SchemaGrammar grammar = const SQLiteSchemaGrammar()]) =>
      grammar.compileColumn(toSpec());
}

/// Schema Blueprint (`Illuminate\Database\Schema\Blueprint`).
class Blueprint {
  final String table;
  final List<ColumnDefinition> columns = [];
  final List<List<String>> compositeIndexes = [];

  Blueprint(this.table);

  ColumnDefinition id([String column = 'id']) {
    final col = ColumnDefinition(column, 'bigInteger')
      ..isPrimary = true
      ..isAutoIncrement = true;
    columns.add(col);
    return col;
  }

  ColumnDefinition string(String column, [int length = 255]) {
    final col = ColumnDefinition(column, 'string', length: length);
    columns.add(col);
    return col;
  }

  ColumnDefinition text(String column) {
    final col = ColumnDefinition(column, 'text');
    columns.add(col);
    return col;
  }

  ColumnDefinition mediumText(String column) {
    final col = ColumnDefinition(column, 'mediumText');
    columns.add(col);
    return col;
  }

  ColumnDefinition longText(String column) {
    final col = ColumnDefinition(column, 'longText');
    columns.add(col);
    return col;
  }

  ColumnDefinition integer(String column) {
    final col = ColumnDefinition(column, 'integer');
    columns.add(col);
    return col;
  }

  ColumnDefinition bigInteger(String column) {
    final col = ColumnDefinition(column, 'bigInteger');
    columns.add(col);
    return col;
  }

  ColumnDefinition unsignedInteger(String column) {
    final col = ColumnDefinition(column, 'unsignedInteger');
    columns.add(col);
    return col;
  }

  ColumnDefinition unsignedSmallInteger(String column) {
    final col = ColumnDefinition(column, 'unsignedSmallInteger');
    columns.add(col);
    return col;
  }

  ColumnDefinition foreignId(String column) => bigInteger(column);

  ColumnDefinition boolean(String column) {
    final col = ColumnDefinition(column, 'boolean');
    columns.add(col);
    return col;
  }

  ColumnDefinition timestamp(String column) {
    final col = ColumnDefinition(column, 'timestamp');
    columns.add(col);
    return col;
  }

  void rememberToken() {
    string('remember_token', 100).nullable();
  }

  void timestamps() {
    timestamp('created_at').nullable();
    timestamp('updated_at').nullable();
  }

  void index(Object columns, [String? name]) {
    if (columns is String) {
      compositeIndexes.add([columns]);
    } else if (columns is List<String>) {
      compositeIndexes.add(columns);
    }
  }
}

/// Schema Builder (`Illuminate\Support\Facades\Schema` / `Illuminate\Database\Schema\Builder`).
class SchemaBuilder {
  final DatabaseConnection connection;
  SchemaBuilder(this.connection);

  SchemaGrammar get _grammar => connection.schemaGrammar;

  List<String> _buildCreateStatements(
      String table, void Function(Blueprint table) callback) {
    final blueprint = Blueprint(table);
    callback(blueprint);
    return _grammar.compileCreateStatements(
      table,
      blueprint.columns.map((c) => c.toSpec()).toList(),
      blueprint.compositeIndexes,
    );
  }

  void create(String table, void Function(Blueprint table) callback) {
    for (final stmt in _buildCreateStatements(table, callback)) {
      connection.statement(stmt);
    }
  }

  Future<void> createAsync(
      String table, void Function(Blueprint table) callback) async {
    for (final stmt in _buildCreateStatements(table, callback)) {
      await connection.statementAsync(stmt);
    }
  }

  void dropIfExists(String table) {
    connection.statement(_grammar.compileDropIfExists(table));
  }

  Future<void> dropIfExistsAsync(String table) {
    return connection.statementAsync(_grammar.compileDropIfExists(table));
  }

  bool hasTable(String table) {
    final row = connection.selectOne(_grammar.compileTableExists(table));
    return row != null;
  }

  Future<bool> hasTableAsync(String table) async {
    final row =
        await connection.selectOneAsync(_grammar.compileTableExists(table));
    return row != null;
  }

  bool hasColumn(String table, String column) {
    final rows = connection.select(_grammar.compileColumnListing(table));
    return rows.any((r) => r['name'] == column);
  }

  Future<bool> hasColumnAsync(String table, String column) async {
    final rows =
        await connection.selectAsync(_grammar.compileColumnListing(table));
    return rows.any((r) => r['name'] == column);
  }
}

/// Base Migration class (`Illuminate\Database\Migrations\Migration`).
abstract class Migration {
  String get name;
  FutureOr<void> up(SchemaBuilder schema);
  FutureOr<void> down(SchemaBuilder schema);
}

/// Migration runner (`Illuminate\Database\Migrations\Migrator`).
class Migrator {
  final DatabaseConnection connection;
  final List<Migration> migrations;

  Migrator(this.connection, this.migrations);

  Future<void> ensureRepository() async {
    await connection.schema.createAsync('migrations', (table) {
      table.id();
      table.string('migration');
      table.integer('batch');
    });
  }

  Future<List<String>> getRan() async {
    await ensureRepository();
    final rows =
        await connection.table('migrations').orderBy('id').getAsync();
    return rows.map((r) => r['migration'] as String).toList();
  }

  Future<int> getNextBatchNumber() async {
    await ensureRepository();
    final row = await connection
        .selectOneAsync('SELECT MAX(batch) AS max_batch FROM migrations');
    return ((row?['max_batch'] as num?)?.toInt() ?? 0) + 1;
  }

  Future<List<String>> run() async {
    await ensureRepository();
    final ran = (await getRan()).toSet();
    final pending = migrations.where((m) => !ran.contains(m.name)).toList();
    if (pending.isEmpty) return [];

    final batch = await getNextBatchNumber();
    final executed = <String>[];
    for (final migration in pending) {
      await migration.up(connection.schema);
      await connection.table('migrations').insertAsync({
        'migration': migration.name,
        'batch': batch,
      });
      executed.add(migration.name);
    }
    return executed;
  }

  Future<List<String>> rollback({int steps = 1}) async {
    await ensureRepository();
    final rows = (await connection
            .table('migrations')
            .orderBy('id', 'desc')
            .getAsync())
        .all();
    if (rows.isEmpty) return [];

    final byName = {for (final m in migrations) m.name: m};
    final rolledBack = <String>[];

    final batches = rows.map((r) => (r['batch'] as num).toInt()).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    final targetBatches = batches.take(steps).toSet();

    for (final row in rows) {
      final batchNum = (row['batch'] as num).toInt();
      if (!targetBatches.contains(batchNum)) continue;
      final name = row['migration'] as String;
      final m = byName[name];
      if (m != null) {
        await m.down(connection.schema);
      }
      await connection
          .table('migrations')
          .where('migration', name)
          .deleteAsync();
      rolledBack.add(name);
    }
    return rolledBack;
  }

  Future<List<String>> reset() async {
    final rows = (await connection
            .table('migrations')
            .orderBy('id', 'desc')
            .getAsync())
        .all();
    final byName = {for (final m in migrations) m.name: m};
    final rolledBack = <String>[];
    for (final row in rows) {
      final name = row['migration'] as String;
      await byName[name]?.down(connection.schema);
      await connection
          .table('migrations')
          .where('migration', name)
          .deleteAsync();
      rolledBack.add(name);
    }
    return rolledBack;
  }

  Future<List<String>> fresh() async {
    for (final m in migrations.reversed) {
      await m.down(connection.schema);
    }
    await connection.schema.dropIfExistsAsync('migrations');
    return run();
  }
}

/// Base Seeder class (`Illuminate\Database\Seeder`).
abstract class Seeder {
  late DatabaseConnection db;
  FutureOr<void> run();
}

/// Base Model Factory (`Illuminate\Database\Eloquent\Factories\Factory`).
abstract class ModelFactory<T extends Model> {
  final DatabaseConnection? connection;
  int _count = 1;

  ModelFactory([this.connection]);

  Map<String, dynamic> definition();

  T makeInstance(Map<String, dynamic> attributes);

  ModelFactory<T> count(int count) {
    _count = count;
    return this;
  }

  List<T> makeMany([Map<String, dynamic> overrides = const {}]) {
    return List.generate(_count, (_) {
      final attrs = {...definition(), ...overrides};
      return makeInstance(attrs);
    });
  }

  T make([Map<String, dynamic> overrides = const {}]) =>
      makeMany(overrides).first;

  T create([Map<String, dynamic> overrides = const {}]) {
    final model = make(overrides);
    model.save();
    return model;
  }

  List<T> createMany([Map<String, dynamic> overrides = const {}]) {
    final models = makeMany(overrides);
    for (final m in models) {
      m.save();
    }
    return models;
  }
}

/// Database Manager (`Illuminate\Database\DatabaseManager`).
class DatabaseManager {
  final Map<String, DatabaseConnection> _connections = {};
  final Map<String, Map<String, dynamic>> _configurations = {};
  final ConnectionFactory _factory;
  String _defaultConnection;

  DatabaseManager({
    String defaultConnection = 'sqlite',
    Map<String, DatabaseConnection>? connections,
    Map<String, Map<String, dynamic>>? configurations,
    ConnectionFactory? factory,
  })  : _defaultConnection = defaultConnection,
        _factory = factory ?? ConnectionFactory() {
    if (connections != null) _connections.addAll(connections);
    if (configurations != null) _configurations.addAll(configurations);
  }

  void addConnection(String name, DatabaseConnection conn) =>
      _connections[name] = conn;

  void addConfiguration(String name, Map<String, dynamic> config) =>
      _configurations[name] = Map<String, dynamic>.from(config);

  void setDefaultConnection(String name) => _defaultConnection = name;

  String getDefaultConnection() => _defaultConnection;

  List<String> getConfiguredConnections() =>
      {..._configurations.keys, ..._connections.keys}.toList()..sort();

  DatabaseConnection connection([String? name]) {
    final key = name ?? _defaultConnection;
    if (_connections.containsKey(key)) {
      return _connections[key]!;
    }
    final cfg = _configurations[key];
    if (cfg != null) {
      final created = _factory.make(cfg, key);
      _connections[key] = created;
      return created;
    }
    throw StateError('Database connection [$key] not configured.');
  }

  QueryBuilder table(String tableName, [String? connectionName]) =>
      connection(connectionName).table(tableName);

  void closeAll() {
    for (final c in _connections.values) {
      c.close();
    }
  }

  Future<void> closeAllAsync() async {
    for (final c in _connections.values) {
      await c.closeAsync();
    }
  }
}

/// Eloquent ORM base Model (`Illuminate\Database\Eloquent\Model`).
abstract class Model implements Arrayable, Jsonable {
  static DatabaseConnection? defaultConnection;

  final Map<String, dynamic> attributes = {};
  final Map<String, dynamic> original = {};
  bool exists = false;
  bool timestamps = true;

  String get table => Str.snake(Str.plural(runtimeType.toString()));
  String get primaryKey => 'id';
  List<String> get fillable => const [];
  List<String> get hidden => const [];
  Map<String, String> get casts => const {};

  DatabaseConnection get connection {
    final conn = defaultConnection;
    if (conn == null) {
      throw StateError('No database connection set on Eloquent Model.');
    }
    return conn;
  }

  Model([Map<String, dynamic>? initialAttributes]) {
    if (initialAttributes != null) {
      fill(initialAttributes);
    }
  }

  void fill(Map<String, dynamic> attrs) {
    final allowed = fillable;
    attrs.forEach((key, val) {
      if (allowed.isEmpty || allowed.contains(key)) {
        setAttribute(key, val);
      }
    });
  }

  void forceFill(Map<String, dynamic> attrs) {
    attrs.forEach(setAttribute);
  }

  dynamic getAttribute(String key) {
    final raw = attributes[key];
    final cast = casts[key];
    if (raw == null || cast == null) return raw;
    switch (cast) {
      case 'int':
      case 'integer':
        return raw is int ? raw : int.tryParse(raw.toString());
      case 'bool':
      case 'boolean':
        return raw == true || raw == 1 || raw == '1';
      case 'datetime':
        return raw is DateTime ? raw : DateTime.tryParse(raw.toString());
      default:
        return raw;
    }
  }

  void setAttribute(String key, dynamic val) {
    if (val is DateTime) {
      attributes[key] = val.toIso8601String();
    } else {
      attributes[key] = val;
    }
  }

  dynamic operator [](String key) => getAttribute(key);
  void operator []=(String key, dynamic val) => setAttribute(key, val);

  dynamic get id => attributes[primaryKey];

  bool get isDirty => attributes.entries
      .any((e) => !original.containsKey(e.key) || original[e.key] != e.value);

  bool save() {
    final now = DateTime.now().toIso8601String();
    if (timestamps) {
      if (!exists && !attributes.containsKey('created_at')) {
        attributes['created_at'] = now;
      }
      attributes['updated_at'] = now;
    }

    if (exists && attributes[primaryKey] != null) {
      final dirty = <String, dynamic>{};
      attributes.forEach((k, v) {
        if (k != primaryKey && original[k] != v) dirty[k] = v;
      });
      if (dirty.isNotEmpty) {
        connection
            .table(table)
            .where(primaryKey, attributes[primaryKey])
            .update(dirty);
      }
    } else {
      final insertAttrs = Map<String, dynamic>.from(attributes);
      final newId = connection.table(table).insert(insertAttrs);
      if (!attributes.containsKey(primaryKey) && newId > 0) {
        attributes[primaryKey] = newId;
      }
      exists = true;
    }

    original
      ..clear()
      ..addAll(attributes);
    return true;
  }

  Future<bool> saveAsync() async {
    final now = DateTime.now().toIso8601String();
    if (timestamps) {
      if (!exists && !attributes.containsKey('created_at')) {
        attributes['created_at'] = now;
      }
      attributes['updated_at'] = now;
    }

    if (exists && attributes[primaryKey] != null) {
      final dirty = <String, dynamic>{};
      attributes.forEach((k, v) {
        if (k != primaryKey && original[k] != v) dirty[k] = v;
      });
      if (dirty.isNotEmpty) {
        await connection
            .table(table)
            .where(primaryKey, attributes[primaryKey])
            .updateAsync(dirty);
      }
    } else {
      final insertAttrs = Map<String, dynamic>.from(attributes);
      final newId = await connection.table(table).insertAsync(insertAttrs);
      if (!attributes.containsKey(primaryKey) && newId > 0) {
        attributes[primaryKey] = newId;
      }
      exists = true;
    }

    original
      ..clear()
      ..addAll(attributes);
    return true;
  }

  bool deleteModel() {
    if (!exists || attributes[primaryKey] == null) return false;
    final deleted = connection
        .table(table)
        .where(primaryKey, attributes[primaryKey])
        .delete();
    if (deleted > 0) {
      exists = false;
      return true;
    }
    return false;
  }

  void hydrateFromRow(Map<String, dynamic> row) {
    attributes
      ..clear()
      ..addAll(row);
    original
      ..clear()
      ..addAll(row);
    exists = true;
  }

  List<R> hasMany<R extends Model>(
    R Function() factory,
    String foreignKey, [
    String localKey = 'id',
  ]) {
    final sample = factory();
    final rows = connection
        .table(sample.table)
        .where(foreignKey, attributes[localKey])
        .get();
    return rows.map((row) => factory()..hydrateFromRow(row)).toList();
  }

  R? hasOne<R extends Model>(
    R Function() factory,
    String foreignKey, [
    String localKey = 'id',
  ]) {
    final list = hasMany(factory, foreignKey, localKey);
    return list.isEmpty ? null : list.first;
  }

  R? belongsTo<R extends Model>(
    R Function() factory,
    String foreignKey, [
    String ownerKey = 'id',
  ]) {
    final fkVal = attributes[foreignKey];
    if (fkVal == null) return null;
    final sample = factory();
    final row = connection.table(sample.table).where(ownerKey, fkVal).first();
    if (row == null) return null;
    return factory()..hydrateFromRow(row);
  }

  @override
  Map<String, dynamic> toArray() {
    final hiddenSet = hidden.toSet();
    final out = <String, dynamic>{};
    attributes.forEach((k, v) {
      if (!hiddenSet.contains(k)) out[k] = v;
    });
    return out;
  }

  @override
  String toJson() => jsonEncodeHelper(toArray());

  static String jsonEncodeHelper(Map<String, dynamic> map) {
    final entries =
        map.entries.map((e) => '"${_esc(e.key)}":${_val(e.value)}').join(',');
    return '{$entries}';
  }

  static String _esc(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('"', r'\"');

  static String _val(dynamic v) {
    if (v == null) return 'null';
    if (v is bool || v is num) return '$v';
    return '"${_esc(v.toString())}"';
  }
}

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
