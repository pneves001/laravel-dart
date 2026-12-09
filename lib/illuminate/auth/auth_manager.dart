part of 'auth.dart';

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
