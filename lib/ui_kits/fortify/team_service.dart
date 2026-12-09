import '../../illuminate/contracts/contracts.dart';
import '../../illuminate/database/database.dart';

/// Manages Jetstream Teams, Memberships, Roles & Permissions.
class TeamService {
  final DatabaseConnection connection;

  static const Map<String, List<String>> rolePermissions = {
    'admin': ['create', 'read', 'update', 'delete'],
    'editor': ['create', 'read', 'update'],
    'viewer': ['read'],
  };

  TeamService(this.connection);

  Future<Map<String, dynamic>> createTeam({
    required int ownerId,
    required String name,
    bool personalTeam = false,
  }) async {
    final now = DateTime.now().toIso8601String();
    final id = await connection.table('teams').insertAsync({
      'user_id': ownerId,
      'name': name,
      'personal_team': personalTeam ? 1 : 0,
      'created_at': now,
      'updated_at': now,
    });
    await setCurrentTeam(ownerId, id);
    return {
      'id': id,
      'user_id': ownerId,
      'name': name,
      'personal_team': personalTeam,
    };
  }

  Future<void> ensurePersonalTeam(int userId, String userName) async {
    final existing = await connection
        .table('teams')
        .where('user_id', userId)
        .where('personal_team', 1)
        .firstAsync();
    if (existing == null) {
      final first = userName.trim().split(' ').first;
      await createTeam(
        ownerId: userId,
        name: "$first's Team",
        personalTeam: true,
      );
    }
  }

  Future<Map<String, dynamic>?> findTeam(int teamId) =>
      connection.table('teams').where('id', teamId).firstAsync();

  Future<void> updateTeamName(int teamId, int actingUserId, String name) async {
    final team = await findTeam(teamId);
    if (team == null) throw HttpException(404, 'Team not found.');
    if ((team['user_id'] as num).toInt() != actingUserId) {
      throw HttpException(403, 'Only the team owner may rename the team.');
    }
    await connection.table('teams').where('id', teamId).updateAsync({
      'name': name,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteTeam(int teamId, int actingUserId) async {
    final team = await findTeam(teamId);
    if (team == null) throw HttpException(404, 'Team not found.');
    if ((team['user_id'] as num).toInt() != actingUserId) {
      throw HttpException(403, 'Only the team owner may delete the team.');
    }
    if (team['personal_team'] == 1 || team['personal_team'] == true) {
      throw HttpException(422, 'Personal teams cannot be deleted.');
    }
    await connection.table('team_user').where('team_id', teamId).deleteAsync();
    await connection.table('team_invitations').where('team_id', teamId).deleteAsync();
    await connection.table('teams').where('id', teamId).deleteAsync();
  }

  Future<void> addMember({
    required int teamId,
    required int actingUserId,
    required int memberUserId,
    String role = 'editor',
  }) async {
    if (!await hasTeamPermission(actingUserId, teamId, 'create')) {
      throw HttpException(403, 'Not authorized to add team members.');
    }
    final existing = await connection
        .table('team_user')
        .where('team_id', teamId)
        .where('user_id', memberUserId)
        .firstAsync();
    final now = DateTime.now().toIso8601String();
    if (existing == null) {
      await connection.table('team_user').insertAsync({
        'team_id': teamId,
        'user_id': memberUserId,
        'role': role,
        'created_at': now,
        'updated_at': now,
      });
    } else {
      await connection
          .table('team_user')
          .where('id', existing['id'])
          .updateAsync({'role': role, 'updated_at': now});
    }
  }

  Future<void> removeMember({
    required int teamId,
    required int actingUserId,
    required int memberUserId,
  }) async {
    if (actingUserId != memberUserId &&
        !await hasTeamPermission(actingUserId, teamId, 'delete')) {
      throw HttpException(403, 'Not authorized to remove team members.');
    }
    await connection
        .table('team_user')
        .where('team_id', teamId)
        .where('user_id', memberUserId)
        .deleteAsync();
  }

  Future<bool> belongsToTeam(int userId, int teamId) async {
    final team = await findTeam(teamId);
    if (team == null) return false;
    if ((team['user_id'] as num).toInt() == userId) return true;
    final membership = await connection
        .table('team_user')
        .where('team_id', teamId)
        .where('user_id', userId)
        .firstAsync();
    return membership != null;
  }

  Future<bool> hasTeamPermission(int userId, int teamId, String permission) async {
    final team = await findTeam(teamId);
    if (team == null) return false;
    if ((team['user_id'] as num).toInt() == userId) return true;
    final membership = await connection
        .table('team_user')
        .where('team_id', teamId)
        .where('user_id', userId)
        .firstAsync();
    if (membership == null) return false;
    final role = membership['role']?.toString() ?? 'viewer';
    return rolePermissions[role]?.contains(permission) ?? false;
  }

  Future<void> setCurrentTeam(int userId, int teamId) async {
    if (!await belongsToTeam(userId, teamId)) {
      throw HttpException(403, 'You do not belong to that team.');
    }
    final now = DateTime.now().toIso8601String();
    final pref = await connection
        .table('user_preferences')
        .where('user_id', userId)
        .firstAsync();
    if (pref == null) {
      await connection.table('user_preferences').insertAsync({
        'user_id': userId,
        'current_team_id': teamId,
        'appearance': 'system',
        'created_at': now,
        'updated_at': now,
      });
    } else {
      await connection
          .table('user_preferences')
          .where('user_id', userId)
          .updateAsync({'current_team_id': teamId, 'updated_at': now});
    }
  }

  Future<List<Map<String, dynamic>>> allTeamsForUser(int userId) async {
    final owned = await connection.table('teams').where('user_id', userId).getAsync();
    final memberships =
        await connection.table('team_user').where('user_id', userId).getAsync();
    final byId = <int, Map<String, dynamic>>{
      for (final t in owned) (t['id'] as num).toInt(): t,
    };
    for (final m in memberships) {
      final tid = (m['team_id'] as num).toInt();
      if (!byId.containsKey(tid)) {
        final t = await findTeam(tid);
        if (t != null) byId[tid] = t;
      }
    }
    return byId.values.toList();
  }
}
