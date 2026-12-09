part of 'queue.dart';

/// Queue Worker (`Illuminate\Queue\Worker`).
class QueueWorker {
  final QueueDriver driver;
  final Map<String, JobDeserializer> registry;

  QueueWorker(this.driver, [Map<String, JobDeserializer>? registry])
      : registry = registry ?? {};

  void register(String name, JobDeserializer factory) => registry[name] = factory;

  Future<bool> runNextJob([String? queue]) async {
    final record = await driver.pop(queue);
    if (record == null) return false;

    final jobName = record.payload['job'] as String;
    final data = (record.payload['data'] as Map<String, dynamic>?) ?? const {};
    final factory = registry[jobName];
    if (factory == null) {
      if (driver is DatabaseQueue) {
        await (driver as DatabaseQueue)
            .logFailed(record, StateError('No handler registered for job [$jobName]'));
      }
      return true;
    }

    try {
      await factory(data).handle();
      if (driver is DatabaseQueue && record.id != null) {
        await (driver as DatabaseQueue).deleteJob(record.id!);
      }
    } catch (e) {
      if (driver is DatabaseQueue) {
        await (driver as DatabaseQueue).logFailed(record, e);
      }
    }
    return true;
  }
}
