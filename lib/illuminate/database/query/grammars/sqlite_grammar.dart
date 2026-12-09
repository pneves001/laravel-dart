part of '../../grammars.dart';

/// SQLite Query Grammar (`Illuminate\Database\Query\Grammars\SQLiteGrammar`).
class SQLiteGrammar extends QueryGrammar {
  const SQLiteGrammar();

  @override
  String get driverName => 'sqlite';

  @override
  String compileTruncate(String table) => 'DELETE FROM ${wrap(table)}';
}
