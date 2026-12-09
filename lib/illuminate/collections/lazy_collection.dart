part of 'collection.dart';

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
