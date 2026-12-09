part of '../cookie.dart';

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
