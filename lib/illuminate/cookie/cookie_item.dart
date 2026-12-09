part of 'cookie.dart';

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
