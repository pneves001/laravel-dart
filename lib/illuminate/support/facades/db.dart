import '../../database/database.dart';
import 'helpers.dart';

class DB {
  DB._();
  static DatabaseConnection connection([String? name]) => app().db.connection(name);
  static QueryBuilder table(String tableName, [String? connectionName]) =>
      app().db.table(tableName, connectionName);
  static List<Map<String, dynamic>> select(String sql, [List<Object?> bindings = const []]) =>
      connection().select(sql, bindings);
  static T transaction<T>(T Function() action) => connection().transaction(action);
  static SqlExpression raw(String sql) => SqlExpression(sql);
}
