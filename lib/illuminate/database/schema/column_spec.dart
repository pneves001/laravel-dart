part of '../grammars.dart';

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
