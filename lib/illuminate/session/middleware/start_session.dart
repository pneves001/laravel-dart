part of '../session.dart';

/// Middleware that starts and saves the session around each request.
class StartSession implements HttpMiddleware {
  final SessionManager manager;
  final bool secure;
  final String sameSite;

  StartSession(this.manager, {this.secure = false, this.sameSite = 'lax'});

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) async {
    if (request is! Request) return next(request);

    final store = manager.driver();
    final existingId = request.cookie(store.name);
    if (existingId != null && existingId.isNotEmpty) {
      store.setId(existingId);
    }
    await store.start();
    request.session = store;

    final response = await next(request);
    await store.save();

    if (response is Response) {
      response.withCookie(Cookie(
        store.name,
        store.getId(),
        minutes: 120,
        secure: secure,
        httpOnly: true,
        sameSite: sameSite,
      ));
    }
    return response;
  }
}
