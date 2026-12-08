/// Illuminate\Queue ported to Dart (QueueManager, SyncQueue, DatabaseQueue, Worker, FailedJobProvider).
library;

import 'dart:async';
import 'dart:convert';

import '../contracts/contracts.dart';
import '../database/database.dart';
import '../support/support.dart';

/// Encoded queued job payload.
class QueuedJobRecord {
  final int? id;
  final String queue;
  final Map<String, dynamic> payload;
  final int attempts;
  final int availableAt;
  final int createdAt;

  QueuedJobRecord({
    this.id,
    required this.queue,
    required this.payload,
    this.attempts = 0,
    required this.availableAt,
    required this.createdAt,
  });
}

typedef JobDeserializer = QueueJobContract Function(Map<String, dynamic> data);

/// Queue driver contract (`Illuminate\Contracts\Queue\Queue`).
abstract class QueueDriver {
  FutureOr<int?> push(String jobName, Map<String, dynamic> data, [String? queue]);
  FutureOr<int?> later(Duration delay, String jobName, Map<String, dynamic> data,
      [String? queue]);
  FutureOr<QueuedJobRecord?> pop([String? queue]);
  FutureOr<int> size([String? queue]);
}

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

/// Database-backed queue matching Laravel's `jobs` and `failed_jobs` tables.
class DatabaseQueue implements QueueDriver {
  final DatabaseConnection connection;
  final String table;
  final String failedTable;
  final String defaultQueue;

  DatabaseQueue(
    this.connection, {
    this.table = 'jobs',
    this.failedTable = 'failed_jobs',
    this.defaultQueue = 'default',
  });

  int _now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  @override
  Future<int?> push(String jobName, Map<String, dynamic> data, [String? queue]) {
    final now = _now();
    return connection.table(table).insertAsync({
      'queue': queue ?? defaultQueue,
      'payload': jsonEncode({'job': jobName, 'data': data, 'uuid': Str.uuid()}),
      'attempts': 0,
      'reserved_at': null,
      'available_at': now,
      'created_at': now,
    });
  }

  @override
  Future<int?> later(Duration delay, String jobName, Map<String, dynamic> data,
      [String? queue]) {
    final now = _now();
    return connection.table(table).insertAsync({
      'queue': queue ?? defaultQueue,
      'payload': jsonEncode({'job': jobName, 'data': data, 'uuid': Str.uuid()}),
      'attempts': 0,
      'reserved_at': null,
      'available_at': now + delay.inSeconds,
      'created_at': now,
    });
  }

  @override
  Future<QueuedJobRecord?> pop([String? queue]) async {
    final q = queue ?? defaultQueue;
    final now = _now();
    final row = await connection
        .table(table)
        .where('queue', q)
        .whereNull('reserved_at')
        .where('available_at', '<=', now)
        .orderBy('id', 'asc')
        .firstAsync();
    if (row == null) return null;

    final id = (row['id'] as num).toInt();
    final attempts = (row['attempts'] as num).toInt() + 1;
    await connection.table(table).where('id', id).updateAsync({
      'reserved_at': now,
      'attempts': attempts,
    });

    return QueuedJobRecord(
      id: id,
      queue: row['queue'] as String,
      payload: jsonDecode(row['payload'] as String) as Map<String, dynamic>,
      attempts: attempts,
      availableAt: (row['available_at'] as num).toInt(),
      createdAt: (row['created_at'] as num).toInt(),
    );
  }

  Future<void> deleteJob(int id) async {
    await connection.table(table).where('id', id).deleteAsync();
  }

  Future<void> logFailed(QueuedJobRecord record, Object error) async {
    await connection.table(failedTable).insertAsync({
      'uuid': record.payload['uuid'] ?? Str.uuid(),
      'connection': 'database',
      'queue': record.queue,
      'payload': jsonEncode(record.payload),
      'exception': error.toString(),
    });
    if (record.id != null) {
      await deleteJob(record.id!);
    }
  }

  @override
  Future<int> size([String? queue]) =>
      connection.table(table).where('queue', queue ?? defaultQueue).countAsync();
}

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
