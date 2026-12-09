part of 'auth.dart';

/// Bearer token guard (`Illuminate\Auth\TokenGuard`).
class TokenGuard implements GuardContract {
  final UserProvider provider;
  final Request request;
  final String inputKey;
  final String storageKey;
  final bool hashTokens;
  final bool allowQueryToken;
  Authenticatable? _user;

  TokenGuard(
    this.provider,
    this.request, {
    this.inputKey = 'api_token',
    this.storageKey = 'api_token',
    this.hashTokens = false,
    this.allowQueryToken = false,
  });

  String _lookupValue(String token) {
    if (!hashTokens) return token;
    return sha256.convert(utf8.encode(token)).toString();
  }

  @override
  Future<bool> check() async => (await user()) != null;

  @override
  Future<bool> guest() async => !(await check());

  @override
  Future<bool> hasUser() async => _user != null;

  @override
  Future<Authenticatable?> user() async {
    if (_user != null) return _user;
    final token = request.bearerToken() ??
        (allowQueryToken ? request.input(inputKey)?.toString() : null);
    if (token != null && token.isNotEmpty) {
      _user = await provider.retrieveByCredentials({storageKey: _lookupValue(token)});
    }
    return _user;
  }

  @override
  Future<dynamic> id() async => (await user())?.getAuthIdentifier();

  @override
  Future<bool> validate([Map<String, dynamic> credentials = const {}]) async {
    final token = credentials[inputKey]?.toString();
    if (token == null || token.isEmpty) return false;
    return (await provider.retrieveByCredentials({storageKey: _lookupValue(token)})) != null;
  }

  @override
  void setUser(Authenticatable user) => _user = user;
}
