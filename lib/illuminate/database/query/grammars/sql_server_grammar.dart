part of '../../grammars.dart';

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
