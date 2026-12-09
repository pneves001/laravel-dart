part of '../database.dart';

/// Migration runner (`Illuminate\Database\Migrations\Migrator`).
class Migrator {
  final DatabaseConnection connection;
  final List<Migration> migrations;

  Migrator(this.connection, this.migrations);

  Future<void> ensureRepository() async {
    await connection.schema.createAsync('migrations', (table) {
      table.id();
      table.string('migration');
      table.integer('batch');
    });
  }

  Future<List<String>> getRan() async {
    await ensureRepository();
    final rows =
        await connection.table('migrations').orderBy('id').getAsync();
    return rows.map((r) => r['migration'] as String).toList();
  }

  Future<int> getNextBatchNumber() async {
    await ensureRepository();
    final row = await connection
        .selectOneAsync('SELECT MAX(batch) AS max_batch FROM migrations');
    return ((row?['max_batch'] as num?)?.toInt() ?? 0) + 1;
  }

  Future<List<String>> run() async {
    await ensureRepository();
    final ran = (await getRan()).toSet();
    final pending = migrations.where((m) => !ran.contains(m.name)).toList();
    if (pending.isEmpty) return [];

    final batch = await getNextBatchNumber();
    final executed = <String>[];
    for (final migration in pending) {
      await migration.up(connection.schema);
      await connection.table('migrations').insertAsync({
        'migration': migration.name,
        'batch': batch,
      });
      executed.add(migration.name);
    }
    return executed;
  }

  Future<List<String>> rollback({int steps = 1}) async {
    await ensureRepository();
    final rows = (await connection
            .table('migrations')
            .orderBy('id', 'desc')
            .getAsync())
        .all();
    if (rows.isEmpty) return [];

    final byName = {for (final m in migrations) m.name: m};
    final rolledBack = <String>[];

    final batches = rows.map((r) => (r['batch'] as num).toInt()).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    final targetBatches = batches.take(steps).toSet();

    for (final row in rows) {
      final batchNum = (row['batch'] as num).toInt();
      if (!targetBatches.contains(batchNum)) continue;
      final name = row['migration'] as String;
      final m = byName[name];
      if (m != null) {
        await m.down(connection.schema);
      }
      await connection
          .table('migrations')
          .where('migration', name)
          .deleteAsync();
      rolledBack.add(name);
    }
    return rolledBack;
  }

  Future<List<String>> reset() async {
    final rows = (await connection
            .table('migrations')
            .orderBy('id', 'desc')
            .getAsync())
        .all();
    final byName = {for (final m in migrations) m.name: m};
    final rolledBack = <String>[];
    for (final row in rows) {
      final name = row['migration'] as String;
      await byName[name]?.down(connection.schema);
      await connection
          .table('migrations')
          .where('migration', name)
          .deleteAsync();
      rolledBack.add(name);
    }
    return rolledBack;
  }

  Future<List<String>> fresh() async {
    for (final m in migrations.reversed) {
      await m.down(connection.schema);
    }
    await connection.schema.dropIfExistsAsync('migrations');
    return run();
  }
}
