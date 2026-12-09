part of '../grammars.dart';

/// Explicit raw SQL expression wrapper that opts out of identifier quoting.
class SqlExpression {
  final String value;
  const SqlExpression(this.value);
  @override
  String toString() => value;
}
