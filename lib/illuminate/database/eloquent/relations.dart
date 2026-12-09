part of '../database.dart';

/// Eloquent relationship helpers mixed into [Model].
mixin ModelRelations {
  DatabaseConnection get connection;
  Map<String, dynamic> get attributes;

  List<R> hasMany<R extends Model>(
    R Function() factory,
    String foreignKey, [
    String localKey = 'id',
  ]) {
    final sample = factory();
    final rows = connection
        .table(sample.table)
        .where(foreignKey, attributes[localKey])
        .get();
    return rows.map((row) => factory()..hydrateFromRow(row)).toList();
  }

  R? hasOne<R extends Model>(
    R Function() factory,
    String foreignKey, [
    String localKey = 'id',
  ]) {
    final list = hasMany(factory, foreignKey, localKey);
    return list.isEmpty ? null : list.first;
  }

  R? belongsTo<R extends Model>(
    R Function() factory,
    String foreignKey, [
    String ownerKey = 'id',
  ]) {
    final fkVal = attributes[foreignKey];
    if (fkVal == null) return null;
    final sample = factory();
    final row = connection.table(sample.table).where(ownerKey, fkVal).first();
    if (row == null) return null;
    return factory()..hydrateFromRow(row);
  }
}
