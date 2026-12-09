part of '../passport.dart';

/// Scope-checking middleware (`Laravel\Passport\Http\Middleware\CheckScopes`).
class CheckScopes implements HttpMiddleware {
  final PassportService passport;
  final List<String> requiredScopes;
  final bool requireAll;

  CheckScopes(this.passport, this.requiredScopes, {this.requireAll = true});

  @override
  Future<dynamic> handle(
    dynamic request,
    FutureOr<dynamic> Function(dynamic request) next,
  ) async {
    if (request is! Request) return next(request);
    final bearer = request.bearerToken();
    if (bearer == null) throw AuthenticationException();
    final resolved = await passport.validateBearerToken(bearer);
    if (resolved == null) throw AuthenticationException();

    final token = resolved.token;
    final ok = requireAll
        ? requiredScopes.every(token.can)
        : requiredScopes.any(token.can);
    if (!ok) {
      throw AuthorizationException('Invalid scope(s) provided.');
    }
    if (resolved.user != null) {
      request.userResolver = () => resolved.user;
    }
    return next(request);
  }
}
