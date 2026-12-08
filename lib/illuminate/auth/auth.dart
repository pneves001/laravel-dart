/// Illuminate\Auth ported to Dart (AuthManager, SessionGuard, TokenGuard, UserProvider, Gate).
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../contracts/contracts.dart';
import '../database/database.dart';
import '../hashing/hashing.dart';
import '../http/http.dart';
import '../session/session.dart';

/// User provider contract (`Illuminate\Contracts\Auth\UserProvider`).
abstract class UserProvider {
  FutureOr<Authenticatable?> retrieveById(dynamic identifier);
  FutureOr<Authenticatable?> retrieveByToken(dynamic identifier, String token);
  FutureOr<Authenticatable?> retrieveByCredentials(Map<String, dynamic> credentials);
  FutureOr<bool> validateCredentials(
      Authenticatable user, Map<String, dynamic> credentials);
}

/// Generic Authenticatable user record for DatabaseUserProvider.
class GenericUser implements Authenticatable, Arrayable {
  final Map<String, dynamic> attributes;

  GenericUser(Map<String, dynamic> attrs)
      : attributes = Map<String, dynamic>.from(attrs);

  @override
  String getAuthIdentifierName() => 'id';

  @override
  dynamic getAuthIdentifier() => attributes[getAuthIdentifierName()];

  @override
  String getAuthPasswordName() => 'password';

  @override
  String? getAuthPassword() => attributes[getAuthPasswordName()]?.toString();

  @override
  String? getRememberToken() => attributes[getRememberTokenName()]?.toString();

  @override
  void setRememberToken(String? value) {
    attributes[getRememberTokenName()] = value;
  }

  @override
  String getRememberTokenName() => 'remember_token';

  dynamic operator [](String key) => attributes[key];

  @override
  Map<String, dynamic> toArray() => Map<String, dynamic>.from(attributes);
}

/// Database-backed UserProvider (`Illuminate\Auth\DatabaseUserProvider`).
class DatabaseUserProvider implements UserProvider {
  final DatabaseConnection connection;
  final HasherContract hasher;
  final String table;
  final Authenticatable Function(Map<String, dynamic> row)? modelFactory;

  DatabaseUserProvider(
    this.connection,
    this.hasher, {
    this.table = 'users',
    this.modelFactory,
  });

  Authenticatable _hydrate(Map<String, dynamic> row) =>
      modelFactory != null ? modelFactory!(row) : GenericUser(row);

  @override
  Future<Authenticatable?> retrieveById(dynamic identifier) async {
    final row =
        await connection.table(table).where('id', identifier).firstAsync();
    return row == null ? null : _hydrate(row);
  }

  @override
  Future<Authenticatable?> retrieveByToken(
      dynamic identifier, String token) async {
    final row = await connection
        .table(table)
        .where('id', identifier)
        .where('remember_token', token)
        .firstAsync();
    return row == null ? null : _hydrate(row);
  }

  @override
  Future<Authenticatable?> retrieveByCredentials(
      Map<String, dynamic> credentials) async {
    final query = connection.table(table);
    var hasCriteria = false;
    credentials.forEach((key, value) {
      if (key == 'password' || key.contains('password')) return;
      query.where(key, value);
      hasCriteria = true;
    });
    if (!hasCriteria) return null;
    final row = await query.firstAsync();
    return row == null ? null : _hydrate(row);
  }

  @override
  bool validateCredentials(Authenticatable user, Map<String, dynamic> credentials) {
    final plain = credentials['password']?.toString();
    final hashed = user.getAuthPassword();
    if (plain == null || hashed == null) return false;
    return hasher.check(plain, hashed);
  }
}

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

/// Authorization response (`Illuminate\Auth\Access\Response`).
class AccessResponse {
  final bool allowed;
  final String? message;
  final String? code;

  const AccessResponse({required this.allowed, this.message, this.code});

  factory AccessResponse.allow([String? message, String? code]) =>
      AccessResponse(allowed: true, message: message, code: code);

  factory AccessResponse.deny([String? message, String? code]) =>
      AccessResponse(allowed: false, message: message, code: code);

  bool get denied => !allowed;

  void authorize() {
    if (denied) {
      throw AuthorizationException(message ?? 'This action is unauthorized.');
    }
  }
}

typedef GateAbility = FutureOr<dynamic> Function(
    Authenticatable? user, List<dynamic> arguments);

/// Authorization Gate (`Illuminate\Auth\Access\Gate`).
class Gate {
  final Authenticatable? Function() userResolver;
  final Map<String, GateAbility> _abilities = {};
  final List<FutureOr<bool?> Function(Authenticatable?, String, List<dynamic>)> _before = [];

  Gate(this.userResolver);

  void define(String ability, GateAbility callback) => _abilities[ability] = callback;

  void before(
      FutureOr<bool?> Function(Authenticatable? user, String ability, List<dynamic> args)
          callback) {
    _before.add(callback);
  }

  bool has(String ability) => _abilities.containsKey(ability);

  Future<bool> allows(String ability, [List<dynamic> arguments = const []]) async {
    final resp = await inspect(ability, arguments);
    return resp.allowed;
  }

  Future<bool> denies(String ability, [List<dynamic> arguments = const []]) async =>
      !(await allows(ability, arguments));

  Future<AccessResponse> inspect(String ability, [List<dynamic> arguments = const []]) async {
    final user = userResolver();
    for (final cb in _before) {
      final res = await cb(user, ability, arguments);
      if (res == true) return AccessResponse.allow();
      if (res == false) return AccessResponse.deny();
    }

    final fn = _abilities[ability];
    if (fn == null) return AccessResponse.deny();
    final result = await fn(user, arguments);
    if (result is AccessResponse) return result;
    return result == true ? AccessResponse.allow() : AccessResponse.deny();
  }

  Future<AccessResponse> authorize(String ability,
      [List<dynamic> arguments = const []]) async {
    final resp = await inspect(ability, arguments);
    resp.authorize();
    return resp;
  }

  Gate forUser(Authenticatable? user) => Gate(() => user)
    .._abilities.addAll(_abilities)
    .._before.addAll(_before);
}

/// Auth Manager (`Illuminate\Auth\AuthManager`).
class AuthManager {
  final Map<String, GuardContract> _guards = {};
  String _defaultGuard;

  AuthManager({String defaultGuard = 'web'}) : _defaultGuard = defaultGuard;

  void addGuard(String name, GuardContract guard) => _guards[name] = guard;

  void setDefaultGuard(String name) => _defaultGuard = name;

  GuardContract guard([String? name]) {
    final key = name ?? _defaultGuard;
    return _guards[key] ?? (throw StateError('Auth guard [$key] is not defined.'));
  }

  FutureOr<bool> check() => guard().check();
  FutureOr<bool> guest() => guard().guest();
  FutureOr<Authenticatable?> user() => guard().user();
  FutureOr<dynamic> id() => guard().id();
}
