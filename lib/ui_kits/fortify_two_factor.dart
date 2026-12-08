/// Two-Factor Authentication (RFC 6238 TOTP), Recovery Codes, Teams,
/// Personal API Tokens, and Browser Session Management for Laravel UI Kits
/// (shared across Jetstream, Livewire Starter Kit, React/Vue/Svelte Starter Kits, and Fortify).
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../illuminate/contracts/contracts.dart';
import '../illuminate/database/database.dart';
import '../illuminate/encryption/encrypter.dart';
import '../illuminate/support/support.dart';

/// Database migration creating tables required for UI Kits, 2FA, Teams, API Tokens, and Appearance.
class CreateUiKitTablesMigration extends Migration {
  @override
  String get name => '2026_01_01_000010_create_ui_kit_tables';

  @override
  Future<void> up(SchemaBuilder schema) async {
    await schema.createAsync('two_factor_credentials', (table) {
      table.id();
      table.foreignId('user_id').unique();
      table.text('secret');
      table.text('recovery_codes');
      table.timestamp('confirmed_at').nullable();
      table.timestamps();
    });

    await schema.createAsync('personal_access_tokens', (table) {
      table.id();
      table.string('tokenable_type');
      table.foreignId('tokenable_id').index();
      table.string('name');
      table.string('token', 64).unique();
      table.text('abilities').nullable();
      table.timestamp('last_used_at').nullable();
      table.timestamp('expires_at').nullable();
      table.timestamps();
    });

    await schema.createAsync('teams', (table) {
      table.id();
      table.foreignId('user_id').index();
      table.string('name');
      table.boolean('personal_team');
      table.timestamps();
    });

    await schema.createAsync('team_user', (table) {
      table.id();
      table.foreignId('team_id').index();
      table.foreignId('user_id').index();
      table.string('role', 40).nullable();
      table.timestamps();
    });

    await schema.createAsync('team_invitations', (table) {
      table.id();
      table.foreignId('team_id').index();
      table.string('email');
      table.string('role', 40).nullable();
      table.timestamps();
    });

    await schema.createAsync('user_preferences', (table) {
      table.id();
      table.foreignId('user_id').unique();
      table.foreignId('current_team_id').nullable();
      table.string('appearance', 20).defaultTo('system');
      table.string('profile_photo_path').nullable();
      table.timestamps();
    });
  }

  @override
  Future<void> down(SchemaBuilder schema) async {
    await schema.dropIfExistsAsync('user_preferences');
    await schema.dropIfExistsAsync('team_invitations');
    await schema.dropIfExistsAsync('team_user');
    await schema.dropIfExistsAsync('teams');
    await schema.dropIfExistsAsync('personal_access_tokens');
    await schema.dropIfExistsAsync('two_factor_credentials');
  }
}

/// Pure-Dart RFC 6238 TOTP & RFC 4648 Base32 generator and verifier.
class TotpAuthenticator {
  TotpAuthenticator._();

  static const String _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  static String generateSecret([int numBytes = 20]) {
    final rng = Random.secure();
    final bytes = Uint8List.fromList(List.generate(numBytes, (_) => rng.nextInt(256)));
    return base32Encode(bytes);
  }

  static String base32Encode(List<int> bytes) {
    final out = StringBuffer();
    var buffer = 0;
    var bitsLeft = 0;
    for (final b in bytes) {
      buffer = (buffer << 8) | (b & 0xff);
      bitsLeft += 8;
      while (bitsLeft >= 5) {
        out.write(_alphabet[(buffer >> (bitsLeft - 5)) & 0x1f]);
        bitsLeft -= 5;
      }
    }
    if (bitsLeft > 0) {
      out.write(_alphabet[(buffer << (5 - bitsLeft)) & 0x1f]);
    }
    return out.toString();
  }

  static Uint8List base32Decode(String input) {
    final cleaned = input.toUpperCase().replaceAll(RegExp(r'[\s=]'), '');
    final out = <int>[];
    var buffer = 0;
    var bitsLeft = 0;
    for (final codeUnit in cleaned.codeUnits) {
      final char = String.fromCharCode(codeUnit);
      final idx = _alphabet.indexOf(char);
      if (idx == -1) {
        throw ArgumentError('Invalid Base32 character [$char].');
      }
      buffer = (buffer << 5) | idx;
      bitsLeft += 5;
      if (bitsLeft >= 8) {
        out.add((buffer >> (bitsLeft - 8)) & 0xff);
        bitsLeft -= 8;
      }
    }
    return Uint8List.fromList(out);
  }

  static String codeAt(
    String base32Secret, {
    DateTime? time,
    int periodSeconds = 30,
    int digits = 6,
  }) {
    final ts = (time ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
    final counter = ts ~/ periodSeconds;
    final msg = ByteData(8)..setUint64(0, counter, Endian.big);
    final key = base32Decode(base32Secret);
    final hmac = Hmac(sha1, key).convert(msg.buffer.asUint8List()).bytes;
    final offset = hmac.last & 0x0f;
    final binCode = ((hmac[offset] & 0x7f) << 24) |
        ((hmac[offset + 1] & 0xff) << 16) |
        ((hmac[offset + 2] & 0xff) << 8) |
        (hmac[offset + 3] & 0xff);
    final mod = pow(10, digits).toInt();
    return (binCode % mod).toString().padLeft(digits, '0');
  }

  static bool verify(
    String base32Secret,
    String code, {
    DateTime? time,
    int window = 1,
    int periodSeconds = 30,
    int digits = 6,
  }) {
    final normalized = code.replaceAll(RegExp(r'\s+'), '');
    if (normalized.length != digits) return false;
    final baseTime = time ?? DateTime.now().toUtc();
    var matched = false;
    for (var step = -window; step <= window; step++) {
      final candidate = codeAt(
        base32Secret,
        time: baseTime.add(Duration(seconds: step * periodSeconds)),
        periodSeconds: periodSeconds,
        digits: digits,
      );
      if (_constantTimeEquals(candidate, normalized)) {
        matched = true;
      }
    }
    return matched;
  }

  static String otpAuthUrl({
    required String issuer,
    required String accountName,
    required String secret,
  }) {
    final encIssuer = Uri.encodeComponent(issuer);
    final encAccount = Uri.encodeComponent(accountName);
    return 'otpauth://totp/$encIssuer:$encAccount?secret=$secret&issuer=$encIssuer&algorithm=SHA1&digits=6&period=30';
  }

  static String qrCodeSvg({
    required String issuer,
    required String accountName,
    required String secret,
  }) {
    final url = otpAuthUrl(issuer: issuer, accountName: accountName, secret: secret);
    final escapedUrl = const HtmlEscape(HtmlEscapeMode.attribute).convert(url);
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120" width="120" height="120" data-otpauth="$escapedUrl">'
        '<rect width="120" height="120" fill="#ffffff"/>'
        '<rect x="10" y="10" width="30" height="30" fill="#111827"/>'
        '<rect x="80" y="10" width="30" height="30" fill="#111827"/>'
        '<rect x="10" y="80" width="30" height="30" fill="#111827"/>'
        '<rect x="52" y="52" width="16" height="16" fill="#111827"/>'
        '</svg>';
  }

  static List<String> generateRecoveryCodes([int count = 8]) {
    final rng = Random.secure();
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    String seg(int len) =>
        List.generate(len, (_) => chars[rng.nextInt(chars.length)]).join();
    return List.generate(count, (_) => '${seg(10)}-${seg(10)}');
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

/// Manages Two-Factor TOTP setup, confirmation, recovery codes, and challenge verification.
class TwoFactorService {
  final DatabaseConnection connection;
  final Encrypter? encrypter;
  final String issuer;

  TwoFactorService(
    this.connection, {
    this.encrypter,
    this.issuer = 'Laravel',
  });

  String _seal(String plain) => encrypter != null ? encrypter!.encryptString(plain) : plain;

  String _unseal(String stored) {
    if (encrypter == null) return stored;
    try {
      return encrypter!.decryptString(stored);
    } catch (_) {
      return stored;
    }
  }

  Future<Map<String, dynamic>> enable(int userId) async {
    final secret = TotpAuthenticator.generateSecret();
    final recoveryCodes = TotpAuthenticator.generateRecoveryCodes();
    final now = DateTime.now().toIso8601String();
    final existing = await connection
        .table('two_factor_credentials')
        .where('user_id', userId)
        .firstAsync();

    final row = {
      'user_id': userId,
      'secret': _seal(secret),
      'recovery_codes': _seal(jsonEncode(recoveryCodes)),
      'confirmed_at': null,
      'updated_at': now,
    };

    if (existing == null) {
      await connection.table('two_factor_credentials').insertAsync({
        ...row,
        'created_at': now,
      });
    } else {
      await connection
          .table('two_factor_credentials')
          .where('user_id', userId)
          .updateAsync(row);
    }

    return {
      'secret': secret,
      'recovery_codes': recoveryCodes,
      'confirmed': false,
    };
  }

  Future<bool> confirm(int userId, String code) async {
    final row = await connection
        .table('two_factor_credentials')
        .where('user_id', userId)
        .firstAsync();
    if (row == null) return false;
    final secret = _unseal(row['secret'].toString());
    if (!TotpAuthenticator.verify(secret, code)) return false;

    final now = DateTime.now().toIso8601String();
    await connection
        .table('two_factor_credentials')
        .where('user_id', userId)
        .updateAsync({
      'confirmed_at': now,
      'updated_at': now,
    });
    return true;
  }

  Future<void> disable(int userId) async {
    await connection
        .table('two_factor_credentials')
        .where('user_id', userId)
        .deleteAsync();
  }

  Future<bool> isEnabled(int userId, {bool requireConfirmed = true}) async {
    final row = await connection
        .table('two_factor_credentials')
        .where('user_id', userId)
        .firstAsync();
    if (row == null) return false;
    if (!requireConfirmed) return true;
    return row['confirmed_at'] != null;
  }

  Future<String?> getSecret(int userId) async {
    final row = await connection
        .table('two_factor_credentials')
        .where('user_id', userId)
        .firstAsync();
    if (row == null) return null;
    return _unseal(row['secret'].toString());
  }

  Future<List<String>> getRecoveryCodes(int userId) async {
    final row = await connection
        .table('two_factor_credentials')
        .where('user_id', userId)
        .firstAsync();
    if (row == null) return const [];
    final decoded = jsonDecode(_unseal(row['recovery_codes'].toString()));
    if (decoded is List) return decoded.map((e) => e.toString()).toList();
    return const [];
  }

  Future<List<String>> regenerateRecoveryCodes(int userId) async {
    final codes = TotpAuthenticator.generateRecoveryCodes();
    final now = DateTime.now().toIso8601String();
    await connection
        .table('two_factor_credentials')
        .where('user_id', userId)
        .updateAsync({
      'recovery_codes': _seal(jsonEncode(codes)),
      'updated_at': now,
    });
    return codes;
  }

  Future<bool> verifyChallenge(
    int userId, {
    String? code,
    String? recoveryCode,
  }) async {
    final row = await connection
        .table('two_factor_credentials')
        .where('user_id', userId)
        .firstAsync();
    if (row == null) return false;

    if (code != null && code.trim().isNotEmpty) {
      final secret = _unseal(row['secret'].toString());
      return TotpAuthenticator.verify(secret, code.trim());
    }

    if (recoveryCode != null && recoveryCode.trim().isNotEmpty) {
      final target = recoveryCode.trim();
      final codes = await getRecoveryCodes(userId);
      final idx = codes.indexWhere((c) => TotpAuthenticator._constantTimeEquals(c, target));
      if (idx == -1) return false;
      final remaining = [...codes]..removeAt(idx);
      await connection
          .table('two_factor_credentials')
          .where('user_id', userId)
          .updateAsync({
        'recovery_codes': _seal(jsonEncode(remaining)),
        'updated_at': DateTime.now().toIso8601String(),
      });
      return true;
    }

    return false;
  }
}

/// Manages Sanctum/Jetstream-style Personal API Tokens stored as SHA-256 hashes.
class PersonalTokenService {
  final DatabaseConnection connection;

  PersonalTokenService(this.connection);

  static String hashToken(String plainTextToken) =>
      sha256.convert(utf8.encode(plainTextToken)).toString();

  Future<Map<String, dynamic>> createToken({
    required int userId,
    required String name,
    List<String> abilities = const ['*'],
    String tokenableType = 'App\\Models\\User',
    DateTime? expiresAt,
  }) async {
    final rawToken = Str.random(48);
    final now = DateTime.now().toIso8601String();
    final id = await connection.table('personal_access_tokens').insertAsync({
      'tokenable_type': tokenableType,
      'tokenable_id': userId,
      'name': name,
      'token': hashToken(rawToken),
      'abilities': jsonEncode(abilities),
      'expires_at': expiresAt?.toIso8601String(),
      'created_at': now,
      'updated_at': now,
    });
    return {
      'id': id,
      'name': name,
      'plainTextToken': '$id|$rawToken',
      'abilities': abilities,
    };
  }

  Future<List<Map<String, dynamic>>> listForUser(int userId) async {
    final rows = await connection
        .table('personal_access_tokens')
        .where('tokenable_id', userId)
        .getAsync();
    return rows.map((r) {
      final decoded = r['abilities'] != null
          ? jsonDecode(r['abilities'].toString())
          : const ['*'];
      return {
        'id': r['id'],
        'name': r['name'],
        'abilities': decoded,
        'last_used_at': r['last_used_at'],
        'expires_at': r['expires_at'],
        'created_at': r['created_at'],
      };
    }).toList();
  }

  Future<Map<String, dynamic>?> findValidToken(String bearerToken) async {
    final parts = bearerToken.split('|');
    final plain = parts.length == 2 ? parts[1] : bearerToken;
    if (plain.isEmpty) return null;
    final hashed = hashToken(plain);

    final row = await connection
        .table('personal_access_tokens')
        .where('token', hashed)
        .firstAsync();
    if (row == null) return null;

    if (parts.length == 2 && row['id'].toString() != parts[0]) {
      return null;
    }
    final exp = row['expires_at']?.toString();
    if (exp != null && DateTime.tryParse(exp)?.isBefore(DateTime.now()) == true) {
      return null;
    }

    await connection
        .table('personal_access_tokens')
        .where('id', row['id'])
        .updateAsync({'last_used_at': DateTime.now().toIso8601String()});

    final abilities = row['abilities'] != null
        ? (jsonDecode(row['abilities'].toString()) as List)
            .map((e) => e.toString())
            .toList()
        : const <String>['*'];

    return {
      ...row,
      'abilities_list': abilities,
    };
  }

  bool tokenCan(Map<String, dynamic> tokenRecord, String ability) {
    final list = (tokenRecord['abilities_list'] as List?)?.cast<String>() ?? const [];
    return list.contains('*') || list.contains(ability);
  }

  Future<void> revokeToken(int userId, int tokenId) async {
    await connection
        .table('personal_access_tokens')
        .where('id', tokenId)
        .where('tokenable_id', userId)
        .deleteAsync();
  }
}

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
