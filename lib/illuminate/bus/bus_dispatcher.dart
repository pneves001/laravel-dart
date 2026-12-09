part of 'bus.dart';

/// Command/Job Bus Dispatcher (`Illuminate\Bus\Dispatcher`).
class BusDispatcher {
  FutureOr<void> Function(QueueJobContract job)? queueHandler;
  final List<Object> dispatched = [];

  BusDispatcher({this.queueHandler});

  Future<dynamic> dispatch(Object command) async {
    dispatched.add(command);
    if (command is QueueJobContract && command is ShouldQueue && queueHandler != null) {
      await queueHandler!(command);
      return null;
    }
    return dispatchSync(command);
  }

  Future<dynamic> dispatchSync(Object command) async {
    if (command is QueueJobContract) {
      await command.handle();
      return null;
    }
    if (command is Function) {
      return await command();
    }
    throw ArgumentError('Unsupported command type: ${command.runtimeType}');
  }

  Future<BusBatch> batch(List<QueueJobContract> jobs,
      {String name = '', DatabaseBatchRepository? repository}) async {
    final b = await repository?.store(name, jobs.length) ??
        BusBatch(
          id: Str.uuid(),
          name: name,
          totalJobs: jobs.length,
          pendingJobs: jobs.length,
          createdAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        );
    for (final job in jobs) {
      await dispatch(job);
      b.pendingJobs = (b.pendingJobs - 1).clamp(0, b.totalJobs);
      await repository?.decrementPendingJobs(b.id);
    }
    b.finishedAt = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return b;
  }
}
