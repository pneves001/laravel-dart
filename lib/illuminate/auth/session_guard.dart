part of 'auth.dart';

/// Session-based stateful guard (`Illuminate\Auth\SessionGuard`).
class SessionGuard implements GuardContract {
  final String name;
  final UserProvider provider;
  final SessionStore session;
  Authenticatable? _user;
  bool _loggedOut = false;

  SessionGuard(this.name, this.provider, this.session);

  String get _sessionKey => 'login_${name}_59ba36addc2b2f9401580f014c7f58ea4e30989d';

  @override
  Future<bool> check() async => (await user()) != null;

  @override
  Future<bool> guest() async => !(await check());

  @override
  Future<bool> hasUser() async => _user != null;

  @override
  Future<Authenticatable?> user() async {
    if (_loggedOut) return null;
    if (_user != null) return _user;

    final id = session.get(_sessionKey);
    if (id != null) {
      _user = await provider.retrieveById(id);
    }
    return _user;
  }

  @override
  Future<dynamic> id() async {
    final u = await user();
    return u?.getAuthIdentifier();
  }

  @override
  Future<bool> validate([Map<String, dynamic> credentials = const {}]) async {
    final u = await provider.retrieveByCredentials(credentials);
    if (u == null) return false;
    return await provider.validateCredentials(u, credentials);
  }

  static String? _dummyTimingHash;

  Future<bool> attempt(Map<String, dynamic> credentials, {bool loginUser = true}) async {
    final u = await provider.retrieveByCredentials(credentials);
    if (u == null) {
      // Equalize verification time when user is not found to resist user-enumeration timing attacks.
      final plain = credentials['password']?.toString() ?? '';
      if (provider is DatabaseUserProvider) {
        final hasher = (provider as DatabaseUserProvider).hasher;
        _dummyTimingHash ??= hasher.make('timing-equalization-dummy');
        hasher.check(plain, _dummyTimingHash!);
      } else {
        _dummyTimingHash ??= Pbkdf2Hasher().make('timing-equalization-dummy');
        Pbkdf2Hasher().check(plain, _dummyTimingHash!);
      }
      return false;
    }
    if (await provider.validateCredentials(u, credentials)) {
      if (loginUser) {
        await login(u);
      }
      return true;
    }
    return false;
  }

  Future<void> login(Authenticatable user) async {
    session.put(_sessionKey, user.getAuthIdentifier());
    await session.regenerate();
    setUser(user);
  }

  Future<void> logout() async {
    _user = null;
    _loggedOut = true;
    session.forget(_sessionKey);
    await session.invalidate();
  }

  @override
  void setUser(Authenticatable user) {
    _user = user;
    _loggedOut = false;
  }
}
