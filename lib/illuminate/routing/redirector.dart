part of 'routing.dart';

/// Redirector helper (`redirect()`).
class Redirector {
  final UrlGenerator url;
  Redirector(this.url);

  RedirectResponse to(String path, [int status = 302]) =>
      RedirectResponse(url.to(path), status);

  RedirectResponse route(String name, [Map<String, dynamic> params = const {}, int status = 302]) =>
      RedirectResponse(url.route(name, params), status);

  RedirectResponse away(String externalUrl, [int status = 302]) =>
      RedirectResponse(externalUrl, status);
}
