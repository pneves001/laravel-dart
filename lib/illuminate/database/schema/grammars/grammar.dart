part of '../../grammars.dart';

/// Base SQL Schema Grammar (`Illuminate\Database\Schema\Grammars\Grammar`).
abstract class SchemaGrammar {
  const SchemaGrammar();

  QueryGrammar get queryGrammar;

  String wrap(String name) => queryGrammar.wrap(name);

  String compileCreate(
    String table,
    List<ColumnSpec> columns,
    List<List<String>> compositeIndexes,
  ) {
    final cols = columns.map(compileColumn).join(', ');
    return 'CREATE TABLE ${wrap(table)} ($cols)';
  }

  List<String> compileCreateStatements(
    String table,
    List<ColumnSpec> columns,
    List<List<String>> compositeIndexes,
  ) {
    final statements = <String>[compileCreate(table, columns, compositeIndexes)];
    for (final col in columns) {
      if (col.hasIndex) {
        statements.add(compileIndex(table, 'idx_${table}_${col.name}', [col.name]));
      }
    }
    for (final cols in compositeIndexes) {
      statements.add(
          compileIndex(table, 'idx_${table}_${cols.join('_')}', cols));
    }
    return statements;
  }

  String compileColumn(ColumnSpec col);

  String compileIndex(String table, String indexName, List<String> columns) {
    final cols = columns.map(wrap).join(', ');
    return 'CREATE INDEX ${wrap(indexName)} ON ${wrap(table)} ($cols)';
  }

  String compileDropIfExists(String table) => 'DROP TABLE IF EXISTS ${wrap(table)}';

  static String escapeSqlLiteral(String value) => value.replaceAll("'", "''");

  String compileTableExists(String table);
  String compileColumnListing(String table);
}
