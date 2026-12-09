part of 'database.dart';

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
