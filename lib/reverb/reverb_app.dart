/// Laravel Reverb Application definition & Pusher HMAC-SHA256 signature verification.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Represents a configured Reverb / Pusher-compatible application.
class ReverbApp {
  final String id;
  final String key;
  final String secret;
  final Duration pingInterval;
  final Duration activityTimeout;
  final int maxMessageSize;
  final int maxConnections;
  final List<String> allowedOrigins;
  final bool enableClientMessages;

  const ReverbApp({
    required this.id,
    required this.key,
    required this.secret,
    this.pingInterval = const Duration(seconds: 60),
    this.activityTimeout = const Duration(seconds: 30),
    this.maxMessageSize = 10000,
    this.maxConnections = 1000,
    this.allowedOrigins = const ['*'],
    this.enableClientMessages = true,
  });

  /// Sign a private or presence channel subscription (`socketId:channelName[:channelData]`).
  String signChannelAuth(
    String socketId,
    String channelName, [
    String? channelData,
  ]) {
    final toSign = channelData != null && channelData.isNotEmpty
        ? '$socketId:$channelName:$channelData'
        : '$socketId:$channelName';
    final sig = _hmacSha256Hex(toSign);
    return '$key:$sig';
  }

  /// Verify a client-supplied `auth` token for a `private-*` or `presence-*` channel.
  bool verifyChannelAuth(
    String socketId,
    String channelName,
    String? authToken, [
    String? channelData,
  ]) {
    if (authToken == null || authToken.isEmpty) return false;
    final expected = signChannelAuth(socketId, channelName, channelData);
    return _constantTimeEquals(expected, authToken);
  }

  /// Sign an HTTP REST API request (`POST /apps/{id}/events`, `GET /apps/{id}/channels`, etc.).
  Map<String, String> signApiQuery(
    String method,
    String path, {
    String? body,
    int? timestamp,
    Map<String, String> extraQuery = const {},
  }) {
    final ts = (timestamp ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000))
        .toString();
    final params = <String, String>{
      'auth_key': key,
      'auth_timestamp': ts,
      'auth_version': '1.0',
      if (body != null && body.isNotEmpty)
        'body_md5': md5.convert(utf8.encode(body)).toString(),
      ...extraQuery,
    };

    final signature = _computeApiSignature(method, path, params);
    return {
      ...params,
      'auth_signature': signature,
    };
  }

  /// Verify a Pusher-signed HTTP REST API request.
  bool verifyApiRequest(
    String method,
    String path,
    Map<String, String> queryParameters, {
    String? body,
    Duration maxClockSkew = const Duration(seconds: 600),
  }) {
    final authKey = queryParameters['auth_key'];
    final authSig = queryParameters['auth_signature'];
    final authTsStr = queryParameters['auth_timestamp'];
    if (authKey != key || authSig == null || authTsStr == null) {
      return false;
    }

    final authTs = int.tryParse(authTsStr);
    if (authTs == null) return false;
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if ((nowSec - authTs).abs() > maxClockSkew.inSeconds) {
      return false;
    }

    if (body != null && body.isNotEmpty) {
      final expectedMd5 = md5.convert(utf8.encode(body)).toString();
      if (queryParameters['body_md5'] != expectedMd5) {
        return false;
      }
    }

    final expectedSig = _computeApiSignature(method, path, queryParameters);
    return _constantTimeEquals(expectedSig, authSig);
  }

  String _computeApiSignature(
    String method,
    String path,
    Map<String, String> queryParameters,
  ) {
    final filtered = Map<String, String>.from(queryParameters)
      ..remove('auth_signature');
    final sortedKeys = filtered.keys.toList()..sort();
    final canonicalQuery = sortedKeys
        .map((k) => '${k.toLowerCase()}=${filtered[k]}')
        .join('&');
    final stringToSign = '${method.toUpperCase()}\n$path\n$canonicalQuery';
    return _hmacSha256Hex(stringToSign);
  }

  String _hmacSha256Hex(String payload) {
    final hmac = Hmac(sha256, utf8.encode(secret));
    return hmac.convert(utf8.encode(payload)).toString();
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

/// Provides lookup of configured Reverb applications by ID or Key.
class ReverbAppProvider {
  final Map<String, ReverbApp> _byId = {};
  final Map<String, ReverbApp> _byKey = {};

  ReverbAppProvider([Iterable<ReverbApp> apps = const []]) {
    for (final app in apps) {
      register(app);
    }
  }

  void register(ReverbApp app) {
    _byId[app.id] = app;
    _byKey[app.key] = app;
  }

  ReverbApp? findById(String id) => _byId[id];
  ReverbApp? findByKey(String key) => _byKey[key];
  List<ReverbApp> all() => _byId.values.toList();
}
