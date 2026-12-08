/// Illuminate\Concurrency ported to Dart (Sync + Isolate.run drivers).
library;

import 'dart:async';
import 'dart:isolate';

/// Concurrency driver contract.
abstract class ConcurrencyDriver {
  Future<List<T>> run<T>(List<FutureOr<T> Function()> tasks);
  void defer(FutureOr<void> Function() task);
}

/// Synchronous / event-loop concurrency driver.
class SyncConcurrencyDriver implements ConcurrencyDriver {
  @override
  Future<List<T>> run<T>(List<FutureOr<T> Function()> tasks) async {
    final results = <T>[];
    for (final task in tasks) {
      results.add(await task());
    }
    return results;
  }

  @override
  void defer(FutureOr<void> Function() task) {
    Future.microtask(task);
  }
}

/// Dart Isolate concurrency driver (`Illuminate\Concurrency\ProcessDriver` equivalent).
class IsolateConcurrencyDriver implements ConcurrencyDriver {
  @override
  Future<List<T>> run<T>(List<FutureOr<T> Function()> tasks) {
    return Future.wait(tasks.map((task) => Isolate.run(task)));
  }

  @override
  void defer(FutureOr<void> Function() task) {
    unawaited(Isolate.run(task));
  }
}

/// Concurrency Manager (`Illuminate\Concurrency\ConcurrencyManager`).
class ConcurrencyManager {
  final Map<String, ConcurrencyDriver> _drivers = {
    'sync': SyncConcurrencyDriver(),
    'isolate': IsolateConcurrencyDriver(),
  };
  final String _defaultDriver;

  ConcurrencyManager({String defaultDriver = 'sync'})
      : _defaultDriver = defaultDriver;

  ConcurrencyDriver driver([String? name]) =>
      _drivers[name ?? _defaultDriver] ?? _drivers['sync']!;

  Future<List<T>> run<T>(List<FutureOr<T> Function()> tasks, [String? driverName]) =>
      driver(driverName).run(tasks);

  void defer(FutureOr<void> Function() task, [String? driverName]) =>
      driver(driverName).defer(task);
}
