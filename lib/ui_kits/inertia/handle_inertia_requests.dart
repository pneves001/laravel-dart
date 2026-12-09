import 'dart:async';

import '../../illuminate/contracts/contracts.dart';
import '../../illuminate/http/http.dart';
import '../../illuminate/session/session.dart';
import 'inertia_response.dart';

/// Middleware matching `App\Http\Middleware\HandleInertiaRequests` in Starter Kits, Breeze & Jetstream.
class HandleInertiaRequests implements HttpMiddleware {
  final String appName;
  final Map<String, dynamic> Function(Request request)? sharedResolver;

  HandleInertiaRequests({
    this.appName = 'Laravel',
    this.sharedResolver,
  });

  @override
  FutureOr<dynamic> handle(
    dynamic request,
    FutureOr<dynamic> Function(dynamic request) next,
  ) async {
    if (request is Request) {
      final user = request.user();
      Map<String, dynamic>? safeUser;
      if (user is Arrayable) {
        final raw = Map<String, dynamic>.from(user.toArray());
        raw.remove('password');
        raw.remove('remember_token');
        raw.remove('two_factor_secret');
        raw.remove('two_factor_recovery_codes');
        safeUser = raw;
      } else if (user is Authenticatable) {
        safeUser = {'id': user.getAuthIdentifier()};
      }

      final session = request.session is SessionStore
          ? request.session as SessionStore
          : null;
      final errors = session?.get('errors') ?? <String, dynamic>{};
      final status = session?.get('status');
      final flash = <String, dynamic>{
        if (status != null) 'status': status,
      };

      final extra = sharedResolver?.call(request) ?? const <String, dynamic>{};

      Inertia.share('name', appName);
      Inertia.share('auth', {'user': safeUser});
      Inertia.share('errors', errors);
      Inertia.share('flash', flash);
      Inertia.share('sidebarOpen', true);
      if (extra.isNotEmpty) {
        Inertia.shareMap(extra);
      }
    }

    return next(request);
  }
}
