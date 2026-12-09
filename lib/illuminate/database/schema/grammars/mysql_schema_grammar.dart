part of '../../grammars.dart';

class MySqlSchemaGrammar extends SchemaGrammar {
  const MySqlSchemaGrammar();

  @override
  QueryGrammar get queryGrammar => const MySqlGrammar();

  @override
  String compileCreate(
    String table,
    List<ColumnSpec> columns,
    List<List<String>> compositeIndexes,
  ) {
    final cols = columns.map(compileColumn).join(', ');
    return 'CREATE TABLE IF NOT EXISTS ${wrap(table)} ($cols) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci';
  }

  @override
  String compileColumn(ColumnSpec col) {
    if (col.isPrimary && col.isAutoIncrement) {
      return '${wrap(col.name)} BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY';
    }
    final parts = <String>[wrap(col.name), _mapType(col)];
    if (!col.isNullable) parts.add('NOT NULL');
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
        return 'TEXT';
      case 'mediumText':
        return 'MEDIUMTEXT';
      case 'longText':
        return 'LONGTEXT';
      case 'integer':
        return 'INT';
      case 'bigInteger':
        return 'BIGINT';
      case 'unsignedInteger':
        return 'INT UNSIGNED';
      case 'unsignedSmallInteger':
        return 'SMALLINT UNSIGNED';
      case 'boolean':
        return 'TINYINT(1)';
      case 'timestamp':
        return 'TIMESTAMP';
      default:
        return col.kind;
    }
  }

  @override
  String compileTableExists(String table) =>
      "SELECT table_name FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = '${SchemaGrammar.escapeSqlLiteral(table)}'";

  @override
  String compileColumnListing(String table) =>
      "SELECT column_name AS name FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = '${SchemaGrammar.escapeSqlLiteral(table)}'";
}

class MariaDbSchemaGrammar extends MySqlSchemaGrammar {
  const MariaDbSchemaGrammar();

  @override
  QueryGrammar get queryGrammar => const MariaDbGrammar();
}
