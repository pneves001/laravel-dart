/// Illuminate\Pagination ported to Dart.
library;

import 'dart:convert';

import '../contracts/contracts.dart';

/// Length-aware paginator (`Illuminate\Pagination\LengthAwarePaginator`).
class LengthAwarePaginator<T> implements Arrayable, Jsonable {
  final List<T> items;
  final int total;
  final int perPage;
  final int currentPage;
  final String path;
  final String pageName;

  LengthAwarePaginator(
    this.items, {
    required this.total,
    required this.perPage,
    required this.currentPage,
    this.path = '/',
    this.pageName = 'page',
  });

  int get lastPage => total == 0 ? 1 : ((total - 1) ~/ perPage) + 1;
  bool get hasMorePages => currentPage < lastPage;
  bool get onFirstPage => currentPage <= 1;
  bool get onLastPage => currentPage >= lastPage;
  int get count => items.length;
  int? get from => items.isEmpty ? null : (currentPage - 1) * perPage + 1;
  int? get to => items.isEmpty ? null : (from! + items.length - 1);

  String url(int page) {
    final p = page < 1 ? 1 : page;
    return '$path?$pageName=$p';
  }

  String? previousPageUrl() => currentPage > 1 ? url(currentPage - 1) : null;
  String? nextPageUrl() => hasMorePages ? url(currentPage + 1) : null;

  @override
  Map<String, dynamic> toArray() => {
        'current_page': currentPage,
        'data': items.map((e) => e is Arrayable ? e.toArray() : e).toList(),
        'first_page_url': url(1),
        'from': from,
        'last_page': lastPage,
        'last_page_url': url(lastPage),
        'next_page_url': nextPageUrl(),
        'path': path,
        'per_page': perPage,
        'prev_page_url': previousPageUrl(),
        'to': to,
        'total': total,
      };

  @override
  String toJson() => jsonEncode(toArray());
}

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
