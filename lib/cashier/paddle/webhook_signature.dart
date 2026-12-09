part of '../cashier_paddle.dart';

/// Verifies Paddle Billing `Paddle-Signature: ts=...;h1=...` HMAC-SHA256 webhook headers.
class PaddleWebhookSignature {
  PaddleWebhookSignature._();

  static String sign(String payload, String secret, {int? timestamp}) {
    final ts = timestamp ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final signedPayload = '$ts:$payload';
    final sig = Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode(signedPayload))
        .toString();
    return 'ts=$ts;h1=$sig';
  }

  static bool verify(
    String payload,
    String? header,
    String secret, {
    Duration tolerance = const Duration(seconds: 300),
  }) {
    if (header == null || header.isEmpty) return false;
    int? ts;
    final hashes = <String>[];
    for (final part in header.split(';')) {
      final kv = part.split('=');
      if (kv.length != 2) continue;
      if (kv[0].trim() == 'ts') ts = int.tryParse(kv[1].trim());
      if (kv[0].trim() == 'h1') hashes.add(kv[1].trim());
    }
    if (ts == null || hashes.isEmpty) return false;

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if ((now - ts).abs() > tolerance.inSeconds) return false;

    final expected = Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode('$ts:$payload'))
        .toString();
    return hashes.any((h) => _constantTimeEquals(h, expected));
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
