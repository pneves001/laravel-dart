/// Illuminate\Collections ported to Dart (`Collection<T>` and `LazyCollection<T>`).
library;

import 'dart:convert';
import '../conditionable/conditionable.dart';
import '../contracts/contracts.dart';

/// Convenience factory matching Laravel's `collect($items)`.
Collection<T> collect<T>([Iterable<T>? items]) => Collection<T>(items);

/// Fluent, immutable-friendly wrapper around a Dart list matching Laravel's Collection.
class Collection<T> extends Iterable<T> with Conditionable<Collection<T>> implements Jsonable {
  final List<T> _items;

  Collection([Iterable<T>? items]) : _items = items == null ? <T>[] : List<T>.from(items);

  factory Collection.empty() => Collection<T>();

  factory Collection.times(int count, T Function(int index) callback) {
    return Collection<T>(List<T>.generate(count, (i) => callback(i + 1)));
  }

  factory Collection.range(int from, int to) {
    final step = from <= to ? 1 : -1;
    final list = <int>[];
    for (var i = from; step > 0 ? i <= to : i >= to; i += step) {
      list.add(i);
    }
    return Collection<T>(list.cast<T>());
  }

  @override
  Iterator<T> get iterator => _items.iterator;

  List<T> all() => List<T>.from(_items);

  int count() => _items.length;

  @override
  int get length => _items.length;

  @override
  bool get isEmpty => _items.isEmpty;

  @override
  bool get isNotEmpty => _items.isNotEmpty;

  T? firstOrNullWhere([bool Function(T item)? test]) {
    if (test == null) return _items.isEmpty ? null : _items.first;
    for (final item in _items) {
      if (test(item)) return item;
    }
    return null;
  }

  T? lastOrNullWhere([bool Function(T item)? test]) {
    if (test == null) return _items.isEmpty ? null : _items.last;
    for (var i = _items.length - 1; i >= 0; i--) {
      if (test(_items[i])) return _items[i];
    }
    return null;
  }

  T? get(int index, [T? defaultValue]) {
    if (index < 0 || index >= _items.length) return defaultValue;
    return _items[index];
  }

  Collection<R> mapItems<R>(R Function(T item, int index) callback) {
    final result = <R>[];
    for (var i = 0; i < _items.length; i++) {
      result.add(callback(_items[i], i));
    }
    return Collection<R>(result);
  }

  Collection<T> filter([bool Function(T item)? test]) {
    if (test == null) {
      return Collection<T>(_items.where((e) => e != null && e != false && e != ''));
    }
    return Collection<T>(_items.where(test));
  }

  Collection<T> reject(bool Function(T item) test) {
    return Collection<T>(_items.where((e) => !test(e)));
  }

  Collection<T> whereField(String key, dynamic value) {
    return filter((item) {
      if (item is Map) return item[key] == value;
      return false;
    });
  }

  Collection<dynamic> pluck(String key) {
    return Collection<dynamic>(_items.map((item) {
      if (item is Map) return item[key];
      return null;
    }));
  }

  Collection<T> push(T item) => Collection<T>([..._items, item]);

  Collection<T> prepend(T item) => Collection<T>([item, ..._items]);

  Collection<T> merge(Iterable<T> other) => Collection<T>([..._items, ...other]);

  @override
  Collection<T> take(int count) {
    if (count >= 0) {
      return Collection<T>(_items.take(count));
    }
    final start = (_items.length + count).clamp(0, _items.length);
    return Collection<T>(_items.sublist(start));
  }

  @override
  Collection<T> skip(int count) => Collection<T>(_items.skip(count));

  Collection<T> slice(int offset, [int? length]) {
    if (offset >= _items.length) return Collection<T>();
    final end = length == null ? _items.length : (offset + length).clamp(0, _items.length);
    return Collection<T>(_items.sublist(offset, end));
  }

  Collection<Collection<T>> chunk(int size) {
    if (size <= 0) return Collection<Collection<T>>();
    final chunks = <Collection<T>>[];
    for (var i = 0; i < _items.length; i += size) {
      final end = (i + size).clamp(0, _items.length);
      chunks.add(Collection<T>(_items.sublist(i, end)));
    }
    return Collection<Collection<T>>(chunks);
  }

  Collection<T> unique([Object? Function(T item)? keySelector]) {
    final seen = <Object?>{};
    final out = <T>[];
    for (final item in _items) {
      final key = keySelector != null ? keySelector(item) : item;
      if (seen.add(key)) {
        out.add(item);
      }
    }
    return Collection<T>(out);
  }

  Collection<T> sortBy(Comparable Function(T item) selector, {bool descending = false}) {
    final copy = List<T>.from(_items);
    copy.sort((a, b) {
      final cmp = selector(a).compareTo(selector(b));
      return descending ? -cmp : cmp;
    });
    return Collection<T>(copy);
  }

  Collection<T> reverse() => Collection<T>(_items.reversed);

  Map<K, Collection<T>> groupBy<K>(K Function(T item) keySelector) {
    final grouped = <K, List<T>>{};
    for (final item in _items) {
      final key = keySelector(item);
      grouped.putIfAbsent(key, () => []).add(item);
    }
    return grouped.map((k, v) => MapEntry(k, Collection<T>(v)));
  }

  Map<K, T> keyBy<K>(K Function(T item) keySelector) {
    final result = <K, T>{};
    for (final item in _items) {
      result[keySelector(item)] = item;
    }
    return result;
  }

  Collection<R> flatMap<R>(Iterable<R> Function(T item) callback) {
    final out = <R>[];
    for (final item in _items) {
      out.addAll(callback(item));
    }
    return Collection<R>(out);
  }

  Collection<dynamic> flatten([int depth = 1 << 30]) {
    final out = <dynamic>[];
    void walk(Iterable<dynamic> list, int currentDepth) {
      for (final item in list) {
        if (item is Iterable && currentDepth > 0) {
          walk(item, currentDepth - 1);
        } else {
          out.add(item);
        }
      }
    }

    walk(_items, depth);
    return Collection<dynamic>(out);
  }

  Collection<T> each(void Function(T item, int index) callback) {
    for (var i = 0; i < _items.length; i++) {
      callback(_items[i], i);
    }
    return this;
  }

  bool containsItem(T item) => _items.contains(item);

  num sum([num Function(T item)? selector]) {
    num total = 0;
    for (final item in _items) {
      if (selector != null) {
        total += selector(item);
      } else if (item is num) {
        total += item;
      }
    }
    return total;
  }

  double? avg([num Function(T item)? selector]) {
    if (_items.isEmpty) return null;
    return sum(selector) / _items.length;
  }

  String implode([String glue = '']) => _items.map((e) => e.toString()).join(glue);

  Collection<T> tap(void Function(Collection<T> collection) callback) {
    callback(this);
    return this;
  }

  R pipe<R>(R Function(Collection<T> collection) callback) => callback(this);

  LazyCollection<T> lazy() => LazyCollection<T>(() sync* {
        yield* _items;
      });

  @override
  String toJson() => jsonEncode(_items);
}

/// Lazy generator-backed collection matching Laravel's `LazyCollection`.
class LazyCollection<T> extends Iterable<T> {
  final Iterable<T> Function() _source;

  LazyCollection(this._source);

  factory LazyCollection.make(Iterable<T> Function() source) => LazyCollection<T>(source);

  @override
  Iterator<T> get iterator => _source().iterator;

  LazyCollection<R> mapLazy<R>(R Function(T item) mapper) =>
      LazyCollection<R>(() => _source().map(mapper));

  LazyCollection<T> filterLazy(bool Function(T item) test) =>
      LazyCollection<T>(() => _source().where(test));

  LazyCollection<T> takeLazy(int count) =>
      LazyCollection<T>(() => _source().take(count));

  Collection<T> collectAll() => Collection<T>(_source());
}
