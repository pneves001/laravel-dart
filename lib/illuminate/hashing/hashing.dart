/// Illuminate\Hashing ported to Dart.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../contracts/contracts.dart';

/// PBKDF2-HMAC-SHA256 hasher (default Dart-native secure password hasher).
class Pbkdf2Hasher implements HasherContract {
  final int defaultRounds;

  Pbkdf2Hasher({this.defaultRounds = 100000});

  @override
  String make(String value, [Map<String, dynamic> options = const {}]) {
    final rounds = (options['rounds'] as int?) ?? defaultRounds;
    final rng = Random.secure();
    final saltBytes = Uint8List.fromList(List<int>.generate(16, (_) => rng.nextInt(256)));
    final salt = base64Url.encode(saltBytes).replaceAll('=', '');
    final derived = _pbkdf2(utf8.encode(value), saltBytes, rounds, 32);
    final hash = base64Url.encode(derived).replaceAll('=', '');
    return '\$pbkdf2-sha256\$r=$rounds\$$salt\$$hash';
  }

  @override
  bool check(String value, String hashedValue, [Map<String, dynamic> options = const {}]) {
    if (hashedValue.isEmpty) return false;
    final parsed = _parse(hashedValue);
    if (parsed == null) return false;
    final derived = _pbkdf2(utf8.encode(value), parsed.salt, parsed.rounds, parsed.hash.length);
    return _constantTimeBytesEqual(derived, parsed.hash);
  }

  @override
  bool needsRehash(String hashedValue, [Map<String, dynamic> options = const {}]) {
    final parsed = _parse(hashedValue);
    if (parsed == null) return true;
    final desiredRounds = (options['rounds'] as int?) ?? defaultRounds;
    return parsed.rounds != desiredRounds;
  }

  @override
  Map<String, dynamic> info(String hashedValue) {
    final parsed = _parse(hashedValue);
    if (parsed == null) {
      return {'algo': null, 'algoName': 'unknown', 'options': <String, dynamic>{}};
    }
    return {
      'algo': 'pbkdf2-sha256',
      'algoName': 'pbkdf2-sha256',
      'options': {'rounds': parsed.rounds},
    };
  }

  static ({int rounds, Uint8List salt, Uint8List hash})? _parse(String encoded) {
    // Format: $pbkdf2-sha256$r=<rounds>$<salt>$<hash>
    if (!encoded.startsWith('\$pbkdf2-sha256\$')) return null;
    final parts = encoded.split('\$');
    if (parts.length != 5) return null;
    final roundsPart = parts[2];
    if (!roundsPart.startsWith('r=')) return null;
    final rounds = int.tryParse(roundsPart.substring(2));
    if (rounds == null || rounds <= 0) return null;
    try {
      final salt = base64Url.decode(_padBase64(parts[3]));
      final hash = base64Url.decode(_padBase64(parts[4]));
      return (rounds: rounds, salt: salt, hash: hash);
    } catch (_) {
      return null;
    }
  }

  static String _padBase64(String input) {
    final rem = input.length % 4;
    if (rem == 0) return input;
    return input + ('=' * (4 - rem));
  }

  static Uint8List _pbkdf2(List<int> password, List<int> salt, int iterations, int keyLength) {
    final hmac = Hmac(sha256, password);
    const hashLen = 32;
    final numBlocks = (keyLength + hashLen - 1) ~/ hashLen;
    final out = BytesBuilder();

    for (var block = 1; block <= numBlocks; block++) {
      final blockHeader = Uint8List(4)
        ..[0] = (block >> 24) & 0xff
        ..[1] = (block >> 16) & 0xff
        ..[2] = (block >> 8) & 0xff
        ..[3] = block & 0xff;

      var u = hmac.convert([...salt, ...blockHeader]).bytes;
      final t = Uint8List.fromList(u);

      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }
      out.add(t);
    }

    return Uint8List.fromList(out.toBytes().sublist(0, keyLength));
  }

  static bool _constantTimeBytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}

/// HashManager matching `Illuminate\Hashing\HashManager`.
class HashManager implements HasherContract {
  final Map<String, HasherContract> _drivers = {};
  String _defaultDriver;

  HashManager({String defaultDriver = 'pbkdf2', int rounds = 100000})
      : _defaultDriver = defaultDriver {
    final pbkdf2 = Pbkdf2Hasher(defaultRounds: rounds);
    _drivers['pbkdf2'] = pbkdf2;
    _drivers['bcrypt'] = pbkdf2;
  }

  void extend(String driver, HasherContract hasher) => _drivers[driver] = hasher;

  void setDefaultDriver(String driver) => _defaultDriver = driver;

  HasherContract driver([String? name]) {
    final key = name ?? _defaultDriver;
    return _drivers[key] ?? (throw StateError('Hash driver [$key] not supported.'));
  }

  @override
  String make(String value, [Map<String, dynamic> options = const {}]) =>
      driver().make(value, options);

  @override
  bool check(String value, String hashedValue, [Map<String, dynamic> options = const {}]) =>
      driver().check(value, hashedValue, options);

  @override
  bool needsRehash(String hashedValue, [Map<String, dynamic> options = const {}]) =>
      driver().needsRehash(hashedValue, options);

  @override
  Map<String, dynamic> info(String hashedValue) => driver().info(hashedValue);
}
