part of 'connections.dart';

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
