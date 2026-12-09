import 'dart:async';

import '../../illuminate/contracts/contracts.dart';

/// Marks a prop to be excluded on initial visits and resolved only during partial reloads.
class LazyProp {
  final FutureOr<dynamic> Function() callback;
  const LazyProp(this.callback);
}

/// Marks a prop as deferred so it resolves asynchronously after initial paint or in partial reloads.
class DeferProp {
  final FutureOr<dynamic> Function() callback;
  final String group;
  const DeferProp(this.callback, [this.group = 'default']);
}

/// Marks a prop to always be included in both full and partial Inertia responses.
class AlwaysProp {
  final dynamic value;
  const AlwaysProp(this.value);
}

/// Recursively resolves lazy/deferred/always props, futures, closures, and Arrayables.
Future<dynamic> resolveInertiaValue(dynamic value) async {
  if (value is LazyProp) return await resolveInertiaValue(await value.callback());
  if (value is DeferProp) return await resolveInertiaValue(await value.callback());
  if (value is AlwaysProp) return await resolveInertiaValue(value.value);
  if (value is Future) return await resolveInertiaValue(await value);
  if (value is Function) return await resolveInertiaValue(await value());
  if (value is Arrayable) return value.toArray();
  if (value is Map) {
    final out = <String, dynamic>{};
    for (final e in value.entries) {
      out[e.key.toString()] = await resolveInertiaValue(e.value);
    }
    return out;
  }
  if (value is List) {
    return Future.wait(value.map(resolveInertiaValue));
  }
  return value;
}
