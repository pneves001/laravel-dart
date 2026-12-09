import 'user.dart';

/// Setup payload returned when enabling TOTP two-factor authentication.
class TwoFactorSetup {
  final String secret;
  final String otpauthUrl;
  final List<String> recoveryCodes;

  const TwoFactorSetup({
    required this.secret,
    required this.otpauthUrl,
    required this.recoveryCodes,
  });

  factory TwoFactorSetup.fromJson(Map<String, dynamic> json) {
    return TwoFactorSetup(
      secret: json['secret']?.toString() ?? '',
      otpauthUrl: json['otpauth_url']?.toString() ?? '',
      recoveryCodes: ((json['recovery_codes'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

/// Result returned from `LaravelClient.login`.
class LoginResult {
  final bool requiresTwoFactor;
  final String? challengeToken;
  final LaravelUser? user;

  const LoginResult({
    this.requiresTwoFactor = false,
    this.challengeToken,
    this.user,
  });
}
