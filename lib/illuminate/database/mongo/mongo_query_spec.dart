part of '../mongodb.dart';

/// Represents a compiled MongoDB query filter, projection, sort, limit, and skip.
class MongoQuerySpec {
  final String collection;
  final Map<String, dynamic> filter;
  final Map<String, dynamic> projection;
  final Map<String, dynamic> sort;
  final int? limit;
  final int? skip;

  const MongoQuerySpec({
    required this.collection,
    this.filter = const {},
    this.projection = const {},
    this.sort = const {},
    this.limit,
    this.skip,
  });

  Map<String, dynamic> toMap() => {
        'collection': collection,
        'filter': filter,
        if (projection.isNotEmpty) 'projection': projection,
        if (sort.isNotEmpty) 'sort': sort,
        if (limit != null) 'limit': limit,
        if (skip != null) 'skip': skip,
      };

  String toJson() => jsonEncode(toMap());
}
