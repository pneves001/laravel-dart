part of '../mongodb.dart';

/// MongoDB Schema Grammar.
class MongoSchemaGrammar extends SchemaGrammar {
  const MongoSchemaGrammar();

  @override
  QueryGrammar get queryGrammar => const MongoGrammar();

  @override
  String compileCreate(
    String table,
    List<ColumnSpec> columns,
    List<List<String>> compositeIndexes,
  ) =>
      'db.createCollection("$table")';

  @override
  String compileColumn(ColumnSpec col) => col.name;

  @override
  String compileDropIfExists(String table) => 'db.getCollection("$table").drop()';

  @override
  String compileTableExists(String table) =>
      'db.getCollectionInfos({name: "$table"})';

  @override
  String compileColumnListing(String table) => 'db.getCollection("$table").findOne()';
}
