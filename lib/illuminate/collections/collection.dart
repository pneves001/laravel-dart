/// Illuminate\Collections ported to Dart (`Collection<T>` and `LazyCollection<T>`).
library;

import 'dart:convert';
import '../conditionable/conditionable.dart';
import '../contracts/contracts.dart';

part 'collection_core.dart';
part 'lazy_collection.dart';

/// Convenience factory matching Laravel's `collect($items)`.
Collection<T> collect<T>([Iterable<T>? items]) => Collection<T>(items);
