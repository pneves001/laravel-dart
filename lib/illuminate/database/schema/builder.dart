part of '../database.dart';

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
