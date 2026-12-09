import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../illuminate/database/database.dart';
import '../../illuminate/support/support.dart';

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
