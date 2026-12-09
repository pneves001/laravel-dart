part of '../database.dart';

/// Column definition for `Blueprint` (`Illuminate\Database\Schema\ColumnDefinition`).
class ColumnDefinition {
  final String name;
  final String kind;
  final int? length;
  bool isPrimary = false;
  bool isAutoIncrement = false;
  bool isNullable = false;
  bool isUnique = false;
  bool hasIndex = false;
  dynamic defaultValue;
  bool useCurrentTimestamp = false;

  ColumnDefinition(this.name, this.kind, {this.length});

  ColumnDefinition nullable([bool value = true]) {
    isNullable = value;
    return this;
  }

  ColumnDefinition unique() {
    isUnique = true;
    return this;
  }

  ColumnDefinition index() {
    hasIndex = true;
    return this;
  }

  ColumnDefinition primary() {
    isPrimary = true;
    return this;
  }

  ColumnDefinition defaultTo(dynamic val) {
    defaultValue = val;
    return this;
  }

  ColumnDefinition useCurrent() {
    useCurrentTimestamp = true;
    return this;
  }

  ColumnSpec toSpec() => ColumnSpec(
        name: name,
        kind: kind,
        length: length,
        isPrimary: isPrimary,
        isAutoIncrement: isAutoIncrement,
        isNullable: isNullable,
        isUnique: isUnique,
        hasIndex: hasIndex,
        defaultValue: defaultValue,
        useCurrentTimestamp: useCurrentTimestamp,
      );

  String toSql([SchemaGrammar grammar = const SQLiteSchemaGrammar()]) =>
      grammar.compileColumn(toSpec());
}
