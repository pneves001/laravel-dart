part of '../../grammars.dart';

class SQLiteSchemaGrammar extends SchemaGrammar {
  const SQLiteSchemaGrammar();

  @override
  QueryGrammar get queryGrammar => const SQLiteGrammar();

  @override
  String compileCreate(
    String table,
    List<ColumnSpec> columns,
    List<List<String>> compositeIndexes,
  ) {
    final cols = columns.map(compileColumn).join(', ');
    return 'CREATE TABLE IF NOT EXISTS ${wrap(table)} ($cols)';
  }

  @override
  String compileIndex(String table, String indexName, List<String> columns) {
    final cols = columns.map(wrap).join(', ');
    return 'CREATE INDEX IF NOT EXISTS ${wrap(indexName)} ON ${wrap(table)} ($cols)';
  }

  @override
  String compileColumn(ColumnSpec col) {
    if (col.isPrimary && col.isAutoIncrement) {
      return '${wrap(col.name)} INTEGER PRIMARY KEY AUTOINCREMENT';
    }
    final parts = <String>[wrap(col.name), _mapType(col)];
    if (col.isPrimary) parts.add('PRIMARY KEY');
    if (!col.isNullable && !col.isPrimary) parts.add('NOT NULL');
    if (col.isUnique && !col.isPrimary) parts.add('UNIQUE');
    if (col.useCurrentTimestamp) {
      parts.add('DEFAULT CURRENT_TIMESTAMP');
    } else if (col.defaultValue != null) {
      final lit = col.defaultValue is String
          ? "'${SchemaGrammar.escapeSqlLiteral(col.defaultValue as String)}'"
          : '${col.defaultValue}';
      parts.add('DEFAULT $lit');
    }
    return parts.join(' ');
  }

  String _mapType(ColumnSpec col) {
    switch (col.kind) {
      case 'string':
        return 'VARCHAR(${col.length ?? 255})';
      case 'text':
      case 'mediumText':
      case 'longText':
        return 'TEXT';
      case 'integer':
      case 'bigInteger':
      case 'unsignedInteger':
      case 'unsignedSmallInteger':
      case 'boolean':
        return 'INTEGER';
      case 'timestamp':
        return 'DATETIME';
      default:
        return col.kind;
    }
  }

  @override
  String compileTableExists(String table) =>
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = '${SchemaGrammar.escapeSqlLiteral(table)}'";

  @override
  String compileColumnListing(String table) => 'PRAGMA table_info(${wrap(table)})';
}
