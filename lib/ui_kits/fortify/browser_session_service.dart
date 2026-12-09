import '../../illuminate/database/database.dart';

/// Manages active database sessions & revoking other browser sessions (Jetstream / Fortify).
class BrowserSessionService {
  final DatabaseConnection connection;

  BrowserSessionService(this.connection);

  Future<List<Map<String, dynamic>>> listSessions(
    int userId, {
    String? currentSessionId,
  }) async {
    final rows = await connection
        .table('sessions')
        .where('user_id', userId)
        .orderBy('last_activity', 'desc')
        .getAsync();
    return rows
        .map((r) => {
              'id': r['id'],
              'ip_address': r['ip_address'],
              'user_agent': r['user_agent'],
              'is_current_device': currentSessionId != null && r['id'] == currentSessionId,
              'last_active': r['last_activity'],
            })
        .toList();
  }

  Future<int> logoutOtherBrowserSessions(
    int userId,
    String currentSessionId,
  ) async {
    final rows = await connection
        .table('sessions')
        .where('user_id', userId)
        .getAsync();
    var removed = 0;
    for (final row in rows) {
      if (row['id'] != currentSessionId) {
        await connection
            .table('sessions')
            .where('id', row['id'])
            .deleteAsync();
        removed++;
      }
    }
    return removed;
  }
}
