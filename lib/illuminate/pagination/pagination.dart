/// Illuminate\Pagination ported to Dart.
library;

import 'dart:convert';

import '../contracts/contracts.dart';

part 'length_aware_paginator.dart';

/// Simple paginator (`Illuminate\Pagination\Paginator`).
class Paginator<T> implements Arrayable, Jsonable {
  final List<T> items;
  final int perPage;
  final int currentPage;
  final bool hasMorePages;
  final String path;

  Paginator(
    List<T> allItems, {
    required this.perPage,
    required this.currentPage,
    this.path = '/',
  })  : hasMorePages = allItems.length > perPage,
        items = allItems.length > perPage
            ? allItems.sublist(0, perPage)
            : List<T>.from(allItems);

  @override
  Map<String, dynamic> toArray() => {
        'current_page': currentPage,
        'data': items.map((e) => e is Arrayable ? e.toArray() : e).toList(),
        'per_page': perPage,
        'has_more': hasMorePages,
        'path': path,
      };

  @override
  String toJson() => jsonEncode(toArray());
}

/// Cursor paginator (`Illuminate\Pagination\CursorPaginator`).
class CursorPaginator<T> implements Arrayable, Jsonable {
  final List<T> items;
  final int perPage;
  final String? nextCursor;
  final String? prevCursor;

  CursorPaginator(
    this.items, {
    required this.perPage,
    this.nextCursor,
    this.prevCursor,
  });

  @override
  Map<String, dynamic> toArray() => {
        'data': items.map((e) => e is Arrayable ? e.toArray() : e).toList(),
        'per_page': perPage,
        'next_cursor': nextCursor,
        'prev_cursor': prevCursor,
      };

  @override
  String toJson() => jsonEncode(toArray());
}
