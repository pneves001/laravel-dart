part of '../../grammars.dart';

class SqlServerSchemaGrammar extends SchemaGrammar {
  const SqlServerSchemaGrammar();

  @override
  QueryGrammar get queryGrammar => const SqlServerGrammar();

  @override
  String compileCreate(
    String table,
    List<ColumnSpec> columns,
    List<List<String>> compositeIndexes,
  ) {
    final cols = columns.map(compileColumn).join(', ');
    final safeTable = SchemaGrammar.escapeSqlLiteral(table);
    return "IF OBJECT_ID(N'$safeTable', N'U') IS NULL CREATE TABLE ${wrap(table)} ($cols)";
  }

  @override
  String compileDropIfExists(String table) {
    final safeTable = SchemaGrammar.escapeSqlLiteral(table);
    return "IF OBJECT_ID(N'$safeTable', N'U') IS NOT NULL DROP TABLE ${wrap(table)}";
  }

  @override
  String compileColumn(ColumnSpec col) {
    if (col.isPrimary && col.isAutoIncrement) {
      return '${wrap(col.name)} BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY';
    }
    final parts = <String>[wrap(col.name), _mapType(col)];
    if (!col.isNullable && !col.isPrimary) {
      parts.add('NOT NULL');
    } else if (col.isNullable) {
      parts.add('NULL');
    }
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
        return 'NVARCHAR(${col.length ?? 255})';
      case 'text':
      case 'mediumText':
      case 'longText':
        return 'NVARCHAR(MAX)';
      case 'integer':
      case 'unsignedInteger':
        return 'INT';
      case 'unsignedSmallInteger':
        return 'SMALLINT';
      case 'bigInteger':
        return 'BIGINT';
      case 'boolean':
        return 'BIT';
      case 'timestamp':
        return 'DATETIME2';
      default:
        return col.kind;
    }
  }

  @override
  String compileTableExists(String table) =>
      "SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = '${SchemaGrammar.escapeSqlLiteral(table)}'";

  @override
  String compileColumnListing(String table) =>
      "SELECT COLUMN_NAME AS name FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = '${SchemaGrammar.escapeSqlLiteral(table)}'";
}
