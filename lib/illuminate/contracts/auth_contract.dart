part of 'contracts.dart';

/// Authenticatable contract (Illuminate\Contracts\Auth\Authenticatable).
abstract class Authenticatable {
  String getAuthIdentifierName();
  dynamic getAuthIdentifier();
  String getAuthPasswordName();
  String? getAuthPassword();
  String? getRememberToken();
  void setRememberToken(String? value);
  String getRememberTokenName();
}

/// Guard contract (Illuminate\Contracts\Auth\Guard).
abstract class GuardContract {
  FutureOr<bool> check();
  FutureOr<bool> guest();
  FutureOr<Authenticatable?> user();
  FutureOr<dynamic> id();
  FutureOr<bool> validate([Map<String, dynamic> credentials = const {}]);
  FutureOr<bool> hasUser();
  void setUser(Authenticatable user);
}
