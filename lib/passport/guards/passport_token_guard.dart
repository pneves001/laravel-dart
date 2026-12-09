part of '../passport.dart';

/// Auth Guard verifying Passport OAuth2 bearer JWT tokens (`passport` driver).
class PassportTokenGuard implements GuardContract {
  final PassportService passport;
  final Request request;
  Authenticatable? _user;
  OAuthToken? _token;

  PassportTokenGuard(this.passport, this.request);

  OAuthToken? get currentToken => _token;

  @override
  Future<bool> check() async => (await user()) != null;

  @override
  Future<bool> guest() async => !(await check());

  @override
  Future<bool> hasUser() async => _user != null;

  @override
  Future<Authenticatable?> user() async {
    if (_user != null) return _user;
    final bearer = request.bearerToken();
    if (bearer == null || bearer.isEmpty) return null;
    final resolved = await passport.validateBearerToken(bearer);
    if (resolved == null) return null;
    _token = resolved.token;
    _user = resolved.user;
    if (_user != null) {
      request.userResolver = () => _user;
    }
    return _user;
  }

  @override
  Future<dynamic> id() async => (await user())?.getAuthIdentifier();

  @override
  Future<bool> validate([Map<String, dynamic> credentials = const {}]) async {
    final token = credentials['token']?.toString();
    if (token == null) return false;
    return (await passport.validateBearerToken(token)) != null;
  }

  @override
  void setUser(Authenticatable user) => _user = user;
}
