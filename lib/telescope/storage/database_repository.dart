part of '../telescope.dart';

/// Database-backed Telescope repository (`Laravel\Telescope\Storage\DatabaseEntriesRepository`).
class DatabaseTelescopeRepository implements TelescopeStorageRepository {
  final DatabaseConnection connection;

  DatabaseTelescopeRepository(this.connection);

  @override
  Future<void> store(List<IncomingEntry> entries) async {
    for (final entry in entries) {
      await connection.table('telescope_entries').insertAsync({
        'uuid': entry.uuid,
        'batch_id': entry.batchId,
        'family_hash': entry.familyHash,
        'should_display_on_index': entry.shouldDisplayOnIndex ? 1 : 0,
        'type': entry.type,
        'content': jsonEncode(entry.content),
        'created_at': entry.createdAt.toIso8601String(),
      });
      for (final tag in entry.tags) {
        await connection.table('telescope_entries_tags').insertAsync({
          'entry_uuid': entry.uuid,
          'tag': tag,
        });
      }
    }
  }

  @override
  Future<List<Map<String, dynamic>>> get({
    String? type,
    int take = 50,
    String? tag,
  }) async {
    final q = connection.table('telescope_entries');
    if (type != null) q.where('type', type);
    q.orderBy('sequence', 'desc').limit(take);
    final rows = (await q.getAsync()).all();
    final out = <Map<String, dynamic>>[];

    for (final row in rows) {
      final uuid = row['uuid'] as String;
      final tagRows = await connection
          .table('telescope_entries_tags')
          .where('entry_uuid', uuid)
          .getAsync();
      final tags = tagRows.map((r) => r['tag'] as String).toList();
      if (tag != null && !tags.contains(tag)) continue;

      out.add({
        'uuid': uuid,
        'batch_id': row['batch_id'],
        'type': row['type'],
        'content': jsonDecode(row['content'] as String),
        'tags': tags,
        'created_at': row['created_at'],
      });
    }
    return out;
  }

  @override
  Future<Map<String, dynamic>?> find(String uuid) async {
    final row = await connection
        .table('telescope_entries')
        .where('uuid', uuid)
        .firstAsync();
    if (row == null) return null;
    final tagRows = await connection
        .table('telescope_entries_tags')
        .where('entry_uuid', uuid)
        .getAsync();
    return {
      'uuid': uuid,
      'batch_id': row['batch_id'],
      'type': row['type'],
      'content': jsonDecode(row['content'] as String),
      'tags': tagRows.map((r) => r['tag'] as String).toList(),
      'created_at': row['created_at'],
    };
  }

  @override
  Future<int> prune(DateTime before) async {
    return connection
        .table('telescope_entries')
        .where('created_at', '<', before.toIso8601String())
        .deleteAsync();
  }

  @override
  Future<void> clear() async {
    await connection.table('telescope_entries_tags').truncateAsync();
    await connection.table('telescope_entries').truncateAsync();
  }
}
