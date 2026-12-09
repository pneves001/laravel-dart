part of 'cookie.dart';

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
