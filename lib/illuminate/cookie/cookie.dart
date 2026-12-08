/// Illuminate\Cookie ported to Dart.
library;

import 'dart:async';

import '../contracts/contracts.dart';
import '../encryption/encrypter.dart';

/// Represents an HTTP Cookie matching Symfony/Laravel Cookie.
class Cookie {
  final String name;
  final String value;
  final int minutes;
  final String path;
  final String? domain;
  final bool secure;
  final bool httpOnly;
  final String sameSite;

  const Cookie(
    this.name,
    this.value, {
    this.minutes = 0,
    this.path = '/',
    this.domain,
    this.secure = false,
    this.httpOnly = true,
    this.sameSite = 'lax',
  });

  Cookie withValue(String newValue) => Cookie(
        name,
        newValue,
        minutes: minutes,
        path: path,
        domain: domain,
        secure: secure,
        httpOnly: httpOnly,
        sameSite: sameSite,
      );

  String toSetCookieHeader() {
    final parts = <String>[
      '${Uri.encodeComponent(name)}=${Uri.encodeComponent(value)}',
      'Path=$path',
    ];
    if (minutes > 0) {
      parts.add('Max-Age=${minutes * 60}');
    } else if (minutes < 0) {
      parts.add('Max-Age=0');
    }
    if (domain != null && domain!.isNotEmpty) {
      parts.add('Domain=$domain');
    }
    if (secure) parts.add('Secure');
    if (httpOnly) parts.add('HttpOnly');
    if (sameSite.isNotEmpty) {
      parts.add('SameSite=${sameSite[0].toUpperCase()}${sameSite.substring(1)}');
    }
    return parts.join('; ');
  }
}

/// Queued cookies jar matching `Illuminate\Cookie\CookieJar`.
class CookieJar {
  final Map<String, Cookie> _queued = {};
  String defaultPath = '/';
  String? defaultDomain;
  bool defaultSecure = false;
  String defaultSameSite = 'lax';

  Cookie make(
    String name,
    String value, {
    int minutes = 0,
    String? path,
    String? domain,
    bool? secure,
    bool httpOnly = true,
    String? sameSite,
  }) {
    return Cookie(
      name,
      value,
      minutes: minutes,
      path: path ?? defaultPath,
      domain: domain ?? defaultDomain,
      secure: secure ?? defaultSecure,
      httpOnly: httpOnly,
      sameSite: sameSite ?? defaultSameSite,
    );
  }

  Cookie forever(String name, String value, {String? path, String? domain}) {
    return make(name, value, minutes: 2628000, path: path, domain: domain);
  }

  Cookie forget(String name, {String? path, String? domain}) {
    return make(name, '', minutes: -2628000, path: path, domain: domain);
  }

  void queue(Cookie cookie) => _queued[cookie.name] = cookie;

  void unqueue(String name) => _queued.remove(name);

  List<Cookie> getQueuedCookies() => _queued.values.toList();

  void flushQueuedCookies() => _queued.clear();
}

/// Middleware that encrypts outgoing cookies and decrypts incoming cookies.
class EncryptCookies implements HttpMiddleware {
  final Encrypter? encrypter;
  final Set<String> except;

  EncryptCookies(this.encrypter, {this.except = const {}});

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) async {
    if (encrypter == null) return next(request);
    // Decrypt incoming cookies on Request if present
    final cookies = (request as dynamic).cookies as Map<String, String>;
    for (final key in cookies.keys.toList()) {
      if (except.contains(key)) continue;
      try {
        cookies[key] = encrypter!.decryptString(cookies[key]!);
      } catch (_) {
        cookies.remove(key);
      }
    }

    final response = await next(request);
    final outCookies = (response as dynamic).cookies as List<Cookie>;
    for (var i = 0; i < outCookies.length; i++) {
      final c = outCookies[i];
      if (!except.contains(c.name) && c.value.isNotEmpty) {
        outCookies[i] = c.withValue(encrypter!.encryptString(c.value));
      }
    }
    return response;
  }
}
