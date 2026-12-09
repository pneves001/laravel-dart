part of '../mongodb.dart';

/// MongoDB SchemaBuilder creating collections & indexes from Laravel `Blueprint`.
class MongoSchemaBuilder extends SchemaBuilder {
  final MongoDbConnection mongoConn;

  MongoSchemaBuilder(this.mongoConn) : super(mongoConn);

  @override
  Future<void> createAsync(
      String table, void Function(Blueprint table) callback) async {
    final blueprint = Blueprint(table);
    callback(blueprint);
    final db = await mongoConn.ensureOpen();
    final existing = await db.getCollectionNames();
    if (!existing.contains(table)) {
      await db.createCollection(table);
    }

    for (final col in blueprint.columns) {
      if (col.isUnique) {
        await db.createIndex(table, keys: {col.name: 1}, unique: true);
      } else if (col.hasIndex) {
        await db.createIndex(table, keys: {col.name: 1});
      }
    }
    for (final cols in blueprint.compositeIndexes) {
      await db.createIndex(
        table,
        keys: {for (final c in cols) c: 1},
      );
    }
  }

  @override
  Future<void> dropIfExistsAsync(String table) async {
    final db = await mongoConn.ensureOpen();
    await db.dropCollection(table);
  }

  @override
  Future<bool> hasTableAsync(String table) async {
    final db = await mongoConn.ensureOpen();
    final names = await db.getCollectionNames();
    return names.contains(table);
  }

  @override
  Future<bool> hasColumnAsync(String table, String column) async {
    final col = await mongoConn.rawCollection(table);
    final doc = await col.findOne();
    return doc != null && doc.containsKey(column);
  }
}
