part of 'socialite.dart';

/// Normalized OAuth2 user returned by Socialite (`Laravel\Socialite\Two\User`).
class SocialiteUser {
  final String id;
  final String? nickname;
  final String? name;
  final String? email;
  final String? avatar;
  final String token;
  final String? refreshToken;
  final int? expiresIn;
  final Map<String, dynamic> raw;

  const SocialiteUser({
    required this.id,
    this.nickname,
    this.name,
    this.email,
    this.avatar,
    required this.token,
    this.refreshToken,
    this.expiresIn,
    this.raw = const {},
  });
}

class InvalidStateException implements Exception {
  final String message;
  InvalidStateException([this.message = 'Invalid OAuth state parameter.']);
  @override
  String toString() => 'InvalidStateException: $message';
}
