part of '../database.dart';

/// Schema Blueprint (`Illuminate\Database\Schema\Blueprint`).
class Blueprint {
  final String table;
  final List<ColumnDefinition> columns = [];
  final List<List<String>> compositeIndexes = [];

  Blueprint(this.table);

  ColumnDefinition id([String column = 'id']) {
    final col = ColumnDefinition(column, 'bigInteger')
      ..isPrimary = true
      ..isAutoIncrement = true;
    columns.add(col);
    return col;
  }

  ColumnDefinition string(String column, [int length = 255]) {
    final col = ColumnDefinition(column, 'string', length: length);
    columns.add(col);
    return col;
  }

  ColumnDefinition text(String column) {
    final col = ColumnDefinition(column, 'text');
    columns.add(col);
    return col;
  }

  ColumnDefinition mediumText(String column) {
    final col = ColumnDefinition(column, 'mediumText');
    columns.add(col);
    return col;
  }

  ColumnDefinition longText(String column) {
    final col = ColumnDefinition(column, 'longText');
    columns.add(col);
    return col;
  }

  ColumnDefinition integer(String column) {
    final col = ColumnDefinition(column, 'integer');
    columns.add(col);
    return col;
  }

  ColumnDefinition bigInteger(String column) {
    final col = ColumnDefinition(column, 'bigInteger');
    columns.add(col);
    return col;
  }

  ColumnDefinition unsignedInteger(String column) {
    final col = ColumnDefinition(column, 'unsignedInteger');
    columns.add(col);
    return col;
  }

  ColumnDefinition unsignedSmallInteger(String column) {
    final col = ColumnDefinition(column, 'unsignedSmallInteger');
    columns.add(col);
    return col;
  }

  ColumnDefinition foreignId(String column) => bigInteger(column);

  ColumnDefinition boolean(String column) {
    final col = ColumnDefinition(column, 'boolean');
    columns.add(col);
    return col;
  }

  ColumnDefinition timestamp(String column) {
    final col = ColumnDefinition(column, 'timestamp');
    columns.add(col);
    return col;
  }

  void rememberToken() {
    string('remember_token', 100).nullable();
  }

  void timestamps() {
    timestamp('created_at').nullable();
    timestamp('updated_at').nullable();
  }

  void index(Object columns, [String? name]) {
    if (columns is String) {
      compositeIndexes.add([columns]);
    } else if (columns is List<String>) {
      compositeIndexes.add(columns);
    }
  }
}
