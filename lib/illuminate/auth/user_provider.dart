part of 'auth.dart';

/// User provider contract (`Illuminate\Contracts\Auth\UserProvider`).
abstract class UserProvider {
  FutureOr<Authenticatable?> retrieveById(dynamic identifier);
  FutureOr<Authenticatable?> retrieveByToken(dynamic identifier, String token);
  FutureOr<Authenticatable?> retrieveByCredentials(Map<String, dynamic> credentials);
  FutureOr<bool> validateCredentials(
      Authenticatable user, Map<String, dynamic> credentials);
}
