/// Query and Schema Grammars for SQLite, MySQL, MariaDB, PostgreSQL, and SQL Server.
library;

/// Metadata for a column defined via `Blueprint`.
class ColumnSpec {
  final String name;
  final String kind;
  final int? length;
  final bool isPrimary;
  final bool isAutoIncrement;
  final bool isNullable;
  final bool isUnique;
  final bool hasIndex;
  final dynamic defaultValue;
  final bool useCurrentTimestamp;

  const ColumnSpec({
    required this.name,
    required this.kind,
    this.length,
    this.isPrimary = false,
    this.isAutoIncrement = false,
    this.isNullable = false,
    this.isUnique = false,
    this.hasIndex = false,
    this.defaultValue,
    this.useCurrentTimestamp = false,
  });
}

/// Explicit raw SQL expression wrapper that opts out of identifier quoting.
class SqlExpression {
  final String value;
  const SqlExpression(this.value);
  @override
  String toString() => value;
}

/// Base SQL Query Grammar (`Illuminate\Database\Query\Grammars\Grammar`).
abstract class QueryGrammar {
  const QueryGrammar();

  String get driverName;

  /// Quote a single identifier segment.
  String wrapSegment(String segment) =>
      segment == '*' ? '*' : '"${segment.replaceAll('"', '""')}"';

  /// Quote a possibly dotted identifier (`users.id` or `users.*`), unless wrapped in [SqlExpression].
  String wrap(Object identifier) {
    if (identifier is SqlExpression) {
      return identifier.value;
    }
    final str = identifier.toString();
    if (str.contains('.')) {
      return str.split('.').map(wrapSegment).join('.');
    }
    return wrapSegment(str);
  }

  /// Placeholder token for the 1-based parameter [position].
  String parameter(int position) => '?';

  String parameterList(int count, [int startAt = 1]) {
    return List.generate(count, (i) => parameter(startAt + i)).join(', ');
  }

  /// Rewrite a SQL template using `?` placeholders into dialect-specific placeholders.
  String substitutePlaceholders(String sqlWithQuestions) => sqlWithQuestions;

  String compileSelect({
    required String table,
    required List<Object> columns,
    required bool distinct,
    required List<String> joins,
    required List<({String boolean, String clause})> wheres,
    required List<String> groups,
    required List<String> orders,
    int? limit,
    int? offset,
  }) {
    final distinctSql = distinct ? 'DISTINCT ' : '';
    final colsSql = columns.map(wrap).join(', ');
    final buf = StringBuffer('SELECT $distinctSql$colsSql FROM ${wrap(table)}');

    if (joins.isNotEmpty) {
      buf.write(' ${joins.join(' ')}');
    }
    if (wheres.isNotEmpty) {
      buf.write(' WHERE ');
      for (var i = 0; i < wheres.length; i++) {
        if (i > 0) buf.write(' ${wheres[i].boolean} ');
        buf.write(wheres[i].clause);
      }
    }
    if (groups.isNotEmpty) {
      buf.write(' GROUP BY ${groups.map(wrap).join(', ')}');
    }
    if (orders.isNotEmpty) {
      buf.write(' ORDER BY ${orders.join(', ')}');
    }
    if (limit != null) {
      buf.write(' LIMIT $limit');
    }
    if (offset != null) {
      buf.write(' OFFSET $offset');
    }
    return substitutePlaceholders(buf.toString());
  }

  String compileInsert(String table, List<String> columns) {
    final wrappedCols = columns.map(wrap).join(', ');
    final placeholders = parameterList(columns.length);
    return 'INSERT INTO ${wrap(table)} ($wrappedCols) VALUES ($placeholders)';
  }

  String compileUpdate(
    String table,
    List<String> columns,
    List<({String boolean, String clause})> wheres,
  ) {
    var paramIndex = 1;
    final sets = columns.map((c) => '${wrap(c)} = ${parameter(paramIndex++)}').join(', ');
    final buf = StringBuffer('UPDATE ${wrap(table)} SET $sets');
    if (wheres.isNotEmpty) {
      buf.write(' WHERE ');
      for (var i = 0; i < wheres.length; i++) {
        if (i > 0) buf.write(' ${wheres[i].boolean} ');
        buf.write(wheres[i].clause);
      }
    }
    return substitutePlaceholders(buf.toString());
  }

  String compileDelete(
    String table,
    List<({String boolean, String clause})> wheres,
  ) {
    final buf = StringBuffer('DELETE FROM ${wrap(table)}');
    if (wheres.isNotEmpty) {
      buf.write(' WHERE ');
      for (var i = 0; i < wheres.length; i++) {
        if (i > 0) buf.write(' ${wheres[i].boolean} ');
        buf.write(wheres[i].clause);
      }
    }
    return substitutePlaceholders(buf.toString());
  }

  String compileTruncate(String table) => 'TRUNCATE TABLE ${wrap(table)}';
}

/// SQLite Query Grammar (`Illuminate\Database\Query\Grammars\SQLiteGrammar`).
class SQLiteGrammar extends QueryGrammar {
  const SQLiteGrammar();

  @override
  String get driverName => 'sqlite';

  @override
  String compileTruncate(String table) => 'DELETE FROM ${wrap(table)}';
}

/// MySQL Query Grammar (`Illuminate\Database\Query\Grammars\MySqlGrammar`).
class MySqlGrammar extends QueryGrammar {
  const MySqlGrammar();

  @override
  String get driverName => 'mysql';

  @override
  String wrapSegment(String segment) =>
      segment == '*' ? '*' : '`${segment.replaceAll('`', '``')}`';
}

/// MariaDB Query Grammar (`Illuminate\Database\Query\Grammars\MariaDbGrammar`).
class MariaDbGrammar extends MySqlGrammar {
  const MariaDbGrammar();

  @override
  String get driverName => 'mariadb';
}

/// PostgreSQL Query Grammar (`Illuminate\Database\Query\Grammars\PostgresGrammar`).
class PostgresGrammar extends QueryGrammar {
  const PostgresGrammar();

  @override
  String get driverName => 'pgsql';

  @override
  String parameter(int position) => '\$$position';

  @override
  String substitutePlaceholders(String sqlWithQuestions) {
    var index = 0;
    return sqlWithQuestions.replaceAllMapped(RegExp(r'\?'), (_) {
      index++;
      return '\$$index';
    });
  }
}

/// SQL Server Query Grammar (`Illuminate\Database\Query\Grammars\SqlServerGrammar`).
class SqlServerGrammar extends QueryGrammar {
  const SqlServerGrammar();

  @override
  String get driverName => 'sqlsrv';

  @override
  String wrapSegment(String segment) =>
      segment == '*' ? '*' : '[${segment.replaceAll(']', ']]')}]';

  @override
  String compileSelect({
    required String table,
    required List<Object> columns,
    required bool distinct,
    required List<String> joins,
    required List<({String boolean, String clause})> wheres,
    required List<String> groups,
    required List<String> orders,
    int? limit,
    int? offset,
  }) {
    final distinctSql = distinct ? 'DISTINCT ' : '';
    final topSql = (limit != null && (offset == null || offset == 0))
        ? 'TOP ($limit) '
        : '';
    final colsSql = columns.map(wrap).join(', ');
    final buf =
        StringBuffer('SELECT $distinctSql$topSql$colsSql FROM ${wrap(table)}');

    if (joins.isNotEmpty) {
      buf.write(' ${joins.join(' ')}');
    }
    if (wheres.isNotEmpty) {
      buf.write(' WHERE ');
      for (var i = 0; i < wheres.length; i++) {
        if (i > 0) buf.write(' ${wheres[i].boolean} ');
        buf.write(wheres[i].clause);
      }
    }
    if (groups.isNotEmpty) {
      buf.write(' GROUP BY ${groups.map(wrap).join(', ')}');
    }

    if (offset != null && offset > 0) {
      final orderSql = orders.isNotEmpty ? orders.join(', ') : '(SELECT 0)';
      buf.write(' ORDER BY $orderSql OFFSET $offset ROWS');
      if (limit != null) {
        buf.write(' FETCH NEXT $limit ROWS ONLY');
      }
    } else if (orders.isNotEmpty) {
      buf.write(' ORDER BY ${orders.join(', ')}');
    }

    return buf.toString();
  }
}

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
