part of 'foundation.dart';

/// Database-backed session handler matching `0001_01_01_000000_create_users_table.php`'s `sessions` table.
class DatabaseSessionHandler implements SessionHandlerContract {
  final DatabaseConnection connection;
  final String table;

  DatabaseSessionHandler(this.connection, {this.table = 'sessions'});

  @override
  bool open(String savePath, String name) => true;

  @override
  bool close() => true;

  @override
  Future<String> read(String sessionId) async {
    final row = await connection.table(table).where('id', sessionId).firstAsync();
    if (row == null) return '';
    return row['payload']?.toString() ?? '';
  }

  @override
  Future<bool> write(String sessionId, String data) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final existing =
        await connection.table(table).where('id', sessionId).firstAsync();
    if (existing == null) {
      await connection.table(table).insertAsync({
        'id': sessionId,
        'user_id': null,
        'ip_address': '127.0.0.1',
        'user_agent': 'laravel-dart',
        'payload': data,
        'last_activity': now,
      });
    } else {
      await connection.table(table).where('id', sessionId).updateAsync({
        'payload': data,
        'last_activity': now,
      });
    }
    return true;
  }

  @override
  Future<bool> destroy(String sessionId) async {
    await connection.table(table).where('id', sessionId).deleteAsync();
    return true;
  }

  @override
  Future<int> gc(int maxLifetime) async {
    final cutoff = (DateTime.now().millisecondsSinceEpoch ~/ 1000) - maxLifetime;
    return connection
        .table(table)
        .where('last_activity', '<', cutoff)
        .deleteAsync();
  }
}
