part of '../../grammars.dart';

class PostgresSchemaGrammar extends SchemaGrammar {
  const PostgresSchemaGrammar();

  @override
  QueryGrammar get queryGrammar => const PostgresGrammar();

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
      return '${wrap(col.name)} BIGSERIAL PRIMARY KEY';
    }
    final parts = <String>[wrap(col.name), _mapType(col)];
    if (!col.isNullable && !col.isPrimary) parts.add('NOT NULL');
    if (col.isPrimary) parts.add('PRIMARY KEY');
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
      case 'unsignedInteger':
        return 'INTEGER';
      case 'unsignedSmallInteger':
        return 'SMALLINT';
      case 'bigInteger':
        return 'BIGINT';
      case 'boolean':
        return 'BOOLEAN';
      case 'timestamp':
        return 'TIMESTAMP(0) WITHOUT TIME ZONE';
      default:
        return col.kind;
    }
  }

  @override
  String compileTableExists(String table) =>
      "SELECT tablename FROM pg_catalog.pg_tables WHERE schemaname = 'public' AND tablename = '${SchemaGrammar.escapeSqlLiteral(table)}'";

  @override
  String compileColumnListing(String table) =>
      "SELECT column_name AS name FROM information_schema.columns WHERE table_schema = 'public' AND table_name = '${SchemaGrammar.escapeSqlLiteral(table)}'";
}
