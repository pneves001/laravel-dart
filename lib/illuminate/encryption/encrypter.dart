/// Illuminate\Encryption ported to Dart (AES-256-CBC + HMAC-SHA256 compatible with Laravel APP_KEY).
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

import '../contracts/contracts.dart';

class EncryptException implements Exception {
  final String message;
  EncryptException(this.message);
  @override
  String toString() => 'EncryptException: $message';
}

class DecryptException implements Exception {
  final String message;
  DecryptException(this.message);
  @override
  String toString() => 'DecryptException: $message';
}

/// Laravel-compatible AES-256-CBC / AES-128-CBC Encrypter with HMAC-SHA256 integrity verification.
class Encrypter implements EncrypterContract {
  final Uint8List _key;
  final String cipher;

  Encrypter(List<int> key, {this.cipher = 'aes-256-cbc'})
      : _key = Uint8List.fromList(key) {
    if (!supported(key, cipher)) {
      throw EncryptException(
        'Unsupported cipher or incorrect key length. Supported ciphers are: aes-128-cbc, aes-256-cbc.',
      );
    }
  }

  /// Create an Encrypter from a Laravel APP_KEY string (`base64:...` or raw 32-byte key).
  factory Encrypter.fromAppKey(String appKey, {String cipher = 'aes-256-cbc'}) {
    final keyBytes = appKey.startsWith('base64:')
        ? base64Decode(appKey.substring(7))
        : utf8.encode(appKey);
    return Encrypter(keyBytes, cipher: cipher);
  }

  static bool supported(List<int> key, String cipher) {
    final normalized = cipher.toLowerCase();
    return (normalized == 'aes-128-cbc' && key.length == 16) ||
        (normalized == 'aes-256-cbc' && key.length == 32);
  }

  static Uint8List generateKey([String cipher = 'aes-256-cbc']) {
    final length = cipher.toLowerCase() == 'aes-128-cbc' ? 16 : 32;
    final rng = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => rng.nextInt(256)));
  }

  static String generateAppKey([String cipher = 'aes-256-cbc']) {
    return 'base64:${base64Encode(generateKey(cipher))}';
  }

  @override
  List<int> getKey() => List<int>.unmodifiable(_key);

  @override
  String encrypt(dynamic value, [bool serialize = true]) {
    final payloadStr = serialize ? jsonEncode(value) : value.toString();
    final rng = Random.secure();
    final ivBytes = Uint8List.fromList(List<int>.generate(16, (_) => rng.nextInt(256)));
    final iv = enc.IV(ivBytes);
    final key = enc.Key(_key);
    final aes = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

    final encrypted = aes.encrypt(payloadStr, iv: iv).base64;
    final ivBase64 = base64Encode(ivBytes);
    final mac = _hash(ivBase64, encrypted);

    final envelope = jsonEncode({
      'iv': ivBase64,
      'value': encrypted,
      'mac': mac,
      'tag': '',
    });
    return base64Encode(utf8.encode(envelope));
  }

  @override
  String encryptString(String value) => encrypt(value, false);

  @override
  dynamic decrypt(String payload, [bool unserialize = true]) {
    final data = _getJsonPayload(payload);
    final ivBase64 = data['iv'] as String;
    final encryptedBase64 = data['value'] as String;

    final iv = enc.IV(base64Decode(ivBase64));
    final key = enc.Key(_key);
    final aes = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

    try {
      final decrypted = aes.decrypt64(encryptedBase64, iv: iv);
      return unserialize ? jsonDecode(decrypted) : decrypted;
    } catch (e) {
      throw DecryptException('Could not decrypt the data: $e');
    }
  }

  @override
  String decryptString(String payload) => decrypt(payload, false) as String;

  String _hash(String ivBase64, String valueBase64) {
    final hmac = Hmac(sha256, _key);
    return hmac.convert(utf8.encode('$ivBase64$valueBase64')).toString();
  }

  Map<String, dynamic> _getJsonPayload(String payload) {
    final Map<String, dynamic> data;
    try {
      final decoded = utf8.decode(base64Decode(payload));
      data = jsonDecode(decoded) as Map<String, dynamic>;
    } catch (_) {
      throw DecryptException('The payload is invalid.');
    }

    if (data['iv'] is! String || data['value'] is! String || data['mac'] is! String) {
      throw DecryptException('The payload is invalid.');
    }

    final expectedMac = _hash(data['iv'] as String, data['value'] as String);
    if (!_constantTimeEquals(expectedMac, data['mac'] as String)) {
      throw DecryptException('The MAC is invalid.');
    }
    return data;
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
