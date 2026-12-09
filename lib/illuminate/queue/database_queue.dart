part of 'queue.dart';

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
