part of 'queue.dart';

/// Synchronous in-process queue (`sync` driver).
class SyncQueue implements QueueDriver {
  final Map<String, JobDeserializer> registry;
  SyncQueue([Map<String, JobDeserializer>? registry])
      : registry = registry ?? {};

  @override
  Future<int?> push(String jobName, Map<String, dynamic> data, [String? queue]) async {
    final builder = registry[jobName];
    if (builder != null) {
      await builder(data).handle();
    }
    return 0;
  }

  @override
  Future<int?> later(Duration delay, String jobName, Map<String, dynamic> data,
          [String? queue]) =>
      push(jobName, data, queue);

  @override
  QueuedJobRecord? pop([String? queue]) => null;

  @override
  int size([String? queue]) => 0;
}
