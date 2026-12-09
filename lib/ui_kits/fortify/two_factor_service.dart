import 'dart:convert';

import '../../illuminate/database/database.dart';
import '../../illuminate/encryption/encrypter.dart';
import 'totp_authenticator.dart';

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

  Future<Map<String, dynamic>?> _findRecord(int userId) => connection
      .table('two_factor_credentials')
      .where('user_id', userId)
      .firstAsync();

  Future<Map<String, dynamic>> enable(int userId) async {
    final secret = TotpAuthenticator.generateSecret();
    final recoveryCodes = TotpAuthenticator.generateRecoveryCodes();
    final now = DateTime.now().toIso8601String();
    final existing = await _findRecord(userId);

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
    final row = await _findRecord(userId);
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
    final row = await _findRecord(userId);
    if (row == null) return false;
    if (!requireConfirmed) return true;
    return row['confirmed_at'] != null;
  }

  Future<String?> getSecret(int userId) async {
    final row = await _findRecord(userId);
    if (row == null) return null;
    return _unseal(row['secret'].toString());
  }

  Future<List<String>> getRecoveryCodes(int userId) async {
    final row = await _findRecord(userId);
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
    final row = await _findRecord(userId);
    if (row == null) return false;

    if (code != null && code.trim().isNotEmpty) {
      final secret = _unseal(row['secret'].toString());
      return TotpAuthenticator.verify(secret, code.trim());
    }

    if (recoveryCode != null && recoveryCode.trim().isNotEmpty) {
      final target = recoveryCode.trim();
      final codes = await getRecoveryCodes(userId);
      final idx = codes.indexWhere((c) => constantTimeEquals(c, target));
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
