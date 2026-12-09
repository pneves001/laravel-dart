part of 'queue.dart';

/// Queue Manager (`Illuminate\Queue\QueueManager`) with `Queue::fake()`.
class QueueManager {
  final Map<String, QueueDriver> _connections = {};
  String _defaultConnection;
  final List<({String job, Map<String, dynamic> data, String? queue})> pushedFake = [];
  bool _faking = false;

  QueueManager({
    String defaultConnection = 'sync',
    Map<String, QueueDriver>? connections,
  }) : _defaultConnection = defaultConnection {
    _connections['sync'] = SyncQueue();
    if (connections != null) _connections.addAll(connections);
  }

  void addConnection(String name, QueueDriver driver) => _connections[name] = driver;

  void setDefaultConnection(String name) => _defaultConnection = name;

  QueueDriver connection([String? name]) {
    final key = name ?? _defaultConnection;
    return _connections[key] ??
        (throw StateError('Queue connection [$key] not defined.'));
  }

  void fake() {
    _faking = true;
    pushedFake.clear();
  }

  Future<int?> push(String jobName, [Map<String, dynamic> data = const {}, String? queue]) async {
    if (_faking) {
      pushedFake.add((job: jobName, data: data, queue: queue));
      return pushedFake.length;
    }
    return await connection().push(jobName, data, queue);
  }

  void assertPushed(String jobName, [bool Function(Map<String, dynamic>)? callback]) {
    final found = pushedFake.any((item) {
      if (item.job != jobName) return false;
      return callback == null || callback(item.data);
    });
    if (!found) {
      throw StateError('The expected [$jobName] job was not pushed.');
    }
  }
}
