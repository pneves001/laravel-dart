part of '../cashier_stripe.dart';

/// Verifies Stripe `Stripe-Signature` HMAC-SHA256 webhook headers.
class StripeWebhookSignature {
  StripeWebhookSignature._();

  static String sign(String payload, String secret, {int? timestamp}) {
    final ts = timestamp ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final signedPayload = '$ts.$payload';
    final sig = Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode(signedPayload))
        .toString();
    return 't=$ts,v1=$sig';
  }

  static bool verify(
    String payload,
    String? header,
    String secret, {
    Duration tolerance = const Duration(seconds: 300),
  }) {
    if (header == null || header.isEmpty) return false;
    int? timestamp;
    final signatures = <String>[];
    for (final part in header.split(',')) {
      final kv = part.split('=');
      if (kv.length != 2) continue;
      if (kv[0].trim() == 't') timestamp = int.tryParse(kv[1].trim());
      if (kv[0].trim() == 'v1') signatures.add(kv[1].trim());
    }
    if (timestamp == null || signatures.isEmpty) return false;

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if ((now - timestamp).abs() > tolerance.inSeconds) return false;

    final expected = Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode('$timestamp.$payload'))
        .toString();
    return signatures.any((s) => _constantTimeEquals(s, expected));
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
