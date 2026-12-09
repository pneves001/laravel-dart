part of '../../grammars.dart';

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
