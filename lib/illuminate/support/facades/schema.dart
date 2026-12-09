import '../../database/database.dart';
import 'db.dart';

class Schema {
  Schema._();
  static SchemaBuilder get _s => DB.connection().schema;
  static void create(String table, void Function(Blueprint table) cb) => _s.create(table, cb);
  static void dropIfExists(String table) => _s.dropIfExists(table);
  static bool hasTable(String table) => _s.hasTable(table);
  static bool hasColumn(String table, String column) => _s.hasColumn(table, column);
}
