/// Illuminate\Bus ported to Dart (BusDispatcher, BusBatch, PendingBatch, DatabaseBatchRepository).
library;

import 'dart:async';
import 'dart:convert';

import '../contracts/contracts.dart';
import '../database/database.dart';
import '../support/support.dart';

/// Represents a job batch matching Laravel's `job_batches` table.
class BusBatch {
  final String id;
  final String name;
  final int totalJobs;
  int pendingJobs;
  int failedJobs;
  final List<String> failedJobIds;
  final int createdAt;
  int? cancelledAt;
  int? finishedAt;

  BusBatch({
    required this.id,
    required this.name,
    required this.totalJobs,
    required this.pendingJobs,
    this.failedJobs = 0,
    List<String>? failedJobIds,
    required this.createdAt,
    this.cancelledAt,
    this.finishedAt,
  }) : failedJobIds = failedJobIds ?? [];

  bool get cancelled => cancelledAt != null;
  bool get finished => finishedAt != null;
  int get processedJobs => totalJobs - pendingJobs;

  int progress() => totalJobs > 0 ? ((processedJobs / totalJobs) * 100).round() : 0;
}

/// Persists batch state to `job_batches` table (`Illuminate\Bus\DatabaseBatchRepository`).
class DatabaseBatchRepository {
  final DatabaseConnection connection;
  final String table;

  DatabaseBatchRepository(this.connection, {this.table = 'job_batches'});

  Future<BusBatch> store(String name, int totalJobs) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final batch = BusBatch(
      id: Str.uuid(),
      name: name,
      totalJobs: totalJobs,
      pendingJobs: totalJobs,
      createdAt: now,
    );
    await connection.table(table).insertAsync({
      'id': batch.id,
      'name': batch.name,
      'total_jobs': batch.totalJobs,
      'pending_jobs': batch.pendingJobs,
      'failed_jobs': batch.failedJobs,
      'failed_job_ids': jsonEncode(batch.failedJobIds),
      'created_at': batch.createdAt,
    });
    return batch;
  }

  Future<BusBatch?> find(String batchId) async {
    final row = await connection.table(table).where('id', batchId).firstAsync();
    if (row == null) return null;
    return BusBatch(
      id: row['id'] as String,
      name: row['name'] as String,
      totalJobs: (row['total_jobs'] as num).toInt(),
      pendingJobs: (row['pending_jobs'] as num).toInt(),
      failedJobs: (row['failed_jobs'] as num).toInt(),
      failedJobIds:
          (jsonDecode(row['failed_job_ids'] as String) as List).cast<String>(),
      createdAt: (row['created_at'] as num).toInt(),
      cancelledAt: (row['cancelled_at'] as num?)?.toInt(),
      finishedAt: (row['finished_at'] as num?)?.toInt(),
    );
  }

  Future<void> decrementPendingJobs(String batchId) async {
    final b = await find(batchId);
    if (b == null) return;
    final nextPending = (b.pendingJobs - 1).clamp(0, b.totalJobs);
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await connection.table(table).where('id', batchId).updateAsync({
      'pending_jobs': nextPending,
      if (nextPending == 0) 'finished_at': now,
    });
  }
}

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
