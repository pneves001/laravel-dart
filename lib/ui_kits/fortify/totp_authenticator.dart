import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Constant-time string comparison helper for secret tokens and TOTP codes.
bool constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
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
      if (constantTimeEquals(candidate, normalized)) {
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
}
