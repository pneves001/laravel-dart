part of '../mongodb.dart';

/// MongoDB Query Grammar (`MongoDB\Laravel\Query\Grammar` equivalent).
class MongoGrammar extends QueryGrammar {
  const MongoGrammar();

  @override
  String get driverName => 'mongodb';

  @override
  String wrapSegment(String segment) => segment;
}
