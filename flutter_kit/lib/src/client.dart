import 'dart:convert';

import 'package:http/http.dart' as http;

/// Persistence interface for Sanctum/Bearer API tokens (swap with secure storage in production).
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Default in-memory [TokenStore] implementation.
class MemoryTokenStore implements TokenStore {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

/// Exception thrown by [LaravelClient] when the server returns a non-2xx HTTP status.
class LaravelHttpException implements Exception {
  final int statusCode;
  final String message;

  const LaravelHttpException(this.statusCode, this.message);

  @override
  String toString() => 'LaravelHttpException($statusCode): $message';
}

/// Exception thrown on HTTP 422 validation responses with field-level errors.
class LaravelValidationException extends LaravelHttpException {
  final Map<String, List<String>> errors;

  const LaravelValidationException(String message, this.errors)
      : super(422, message);
}

/// Authenticated user DTO returned by Laravel Dart backend endpoints.
class LaravelUser {
  final int id;
  final String name;
  final String email;
  final String? emailVerifiedAt;
  final String appearance;
  final int? currentTeamId;
  final Map<String, dynamic> raw;

  const LaravelUser({
    required this.id,
    required this.name,
    required this.email,
    this.emailVerifiedAt,
    this.appearance = 'system',
    this.currentTeamId,
    this.raw = const {},
  });

  factory LaravelUser.fromJson(Map<String, dynamic> json) {
    return LaravelUser(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      emailVerifiedAt: json['email_verified_at']?.toString(),
      appearance: json['appearance']?.toString() ?? 'system',
      currentTeamId: (json['current_team_id'] as num?)?.toInt(),
      raw: Map<String, dynamic>.from(json),
    );
  }
}

/// Team DTO matching Jetstream/Starter Kit teams.
class LaravelTeam {
  final int id;
  final int ownerId;
  final String name;
  final bool personalTeam;

  const LaravelTeam({
    required this.id,
    required this.ownerId,
    required this.name,
    this.personalTeam = false,
  });

  factory LaravelTeam.fromJson(Map<String, dynamic> json) {
    return LaravelTeam(
      id: (json['id'] as num).toInt(),
      ownerId: (json['user_id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      personalTeam: json['personal_team'] == 1 || json['personal_team'] == true,
    );
  }
}

/// Personal API token DTO.
class LaravelApiToken {
  final int id;
  final String name;
  final List<String> abilities;
  final String? plainTextToken;
  final String? lastUsedAt;

  const LaravelApiToken({
    required this.id,
    required this.name,
    this.abilities = const ['*'],
    this.plainTextToken,
    this.lastUsedAt,
  });

  factory LaravelApiToken.fromJson(Map<String, dynamic> json) {
    final rawAb = json['abilities'];
    final abilitiesList = rawAb is List
        ? rawAb.map((e) => e.toString()).toList()
        : const <String>['*'];
    return LaravelApiToken(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? '',
      abilities: abilitiesList,
      plainTextToken: json['plainTextToken']?.toString(),
      lastUsedAt: json['last_used_at']?.toString(),
    );
  }
}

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

/// Result returned from [LaravelClient.login].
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

/// Typed HTTP client communicating with Laravel Dart's Flutter / Sanctum API endpoints.
class LaravelClient {
  final String baseUrl;
  final http.Client _http;
  final TokenStore tokenStore;

  LaravelClient({
    required this.baseUrl,
    http.Client? httpClient,
    TokenStore? tokenStore,
  })  : _http = httpClient ?? http.Client(),
        tokenStore = tokenStore ?? MemoryTokenStore();

  Uri _uri(String path) {
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$cleanBase$cleanPath');
  }

  Future<Map<String, String>> _headers() async {
    final token = await tokenStore.read();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final hdrs = await _headers();
    final url = _uri(path);
    final encoded = body != null ? jsonEncode(body) : null;

    final http.Response res;
    switch (method.toUpperCase()) {
      case 'GET':
        res = await _http.get(url, headers: hdrs);
      case 'POST':
        res = await _http.post(url, headers: hdrs, body: encoded);
      case 'PUT':
        res = await _http.put(url, headers: hdrs, body: encoded);
      case 'PATCH':
        res = await _http.patch(url, headers: hdrs, body: encoded);
      case 'DELETE':
        res = await _http.delete(url, headers: hdrs, body: encoded);
      default:
        throw ArgumentError('Unsupported HTTP method [$method].');
    }

    Map<String, dynamic> decoded = {};
    if (res.body.isNotEmpty) {
      final raw = jsonDecode(res.body);
      if (raw is Map<String, dynamic>) {
        decoded = raw;
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded;
    }

    final msg = decoded['message']?.toString() ?? 'Request failed (${res.statusCode}).';
    if (res.statusCode == 422) {
      final rawErrors = decoded['errors'];
      final fieldErrors = <String, List<String>>{};
      if (rawErrors is Map) {
        rawErrors.forEach((k, v) {
          fieldErrors[k.toString()] = v is List
              ? v.map((e) => e.toString()).toList()
              : [v.toString()];
        });
      }
      throw LaravelValidationException(msg, fieldErrors);
    }

    throw LaravelHttpException(res.statusCode, msg);
  }

  Future<LaravelUser> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    String deviceName = 'flutter-app',
  }) async {
    final json = await _request('POST', '/api/register', {
      'name': name,
      'email': email,
      'password': password,
      'password_confirmation': passwordConfirmation,
      'device_name': deviceName,
    });
    final token = json['plainTextToken']?.toString();
    if (token != null && token.isNotEmpty) {
      await tokenStore.write(token);
    }
    return LaravelUser.fromJson((json['user'] as Map<String, dynamic>?) ?? const {});
  }

  Future<LoginResult> login({
    required String email,
    required String password,
    String deviceName = 'flutter-app',
  }) async {
    final json = await _request('POST', '/api/login', {
      'email': email,
      'password': password,
      'device_name': deviceName,
    });
    if (json['two_factor'] == true) {
      return LoginResult(
        requiresTwoFactor: true,
        challengeToken: json['challenge_token']?.toString(),
      );
    }
    final token = json['plainTextToken']?.toString();
    if (token != null && token.isNotEmpty) {
      await tokenStore.write(token);
    }
    return LoginResult(
      user: LaravelUser.fromJson((json['user'] as Map<String, dynamic>?) ?? const {}),
    );
  }

  Future<LaravelUser> verifyTwoFactorChallenge({
    required String challengeToken,
    String? code,
    String? recoveryCode,
    String deviceName = 'flutter-app',
  }) async {
    final json = await _request('POST', '/api/two-factor-challenge', {
      'challenge_token': challengeToken,
      if (code != null && code.isNotEmpty) 'code': code,
      if (recoveryCode != null && recoveryCode.isNotEmpty) 'recovery_code': recoveryCode,
      'device_name': deviceName,
    });
    final token = json['plainTextToken']?.toString();
    if (token != null && token.isNotEmpty) {
      await tokenStore.write(token);
    }
    return LaravelUser.fromJson((json['user'] as Map<String, dynamic>?) ?? const {});
  }

  Future<void> logout() async {
    try {
      await _request('POST', '/api/logout');
    } finally {
      await tokenStore.clear();
    }
  }

  Future<LaravelUser> currentUser() async {
    final json = await _request('GET', '/api/user');
    return LaravelUser.fromJson(json);
  }

  Future<String> forgotPassword(String email) async {
    final json = await _request('POST', '/api/forgot-password', {'email': email});
    return json['status']?.toString() ?? 'Sent.';
  }

  Future<String> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    final json = await _request('POST', '/api/reset-password', {
      'token': token,
      'email': email,
      'password': password,
      'password_confirmation': passwordConfirmation,
    });
    return json['status']?.toString() ?? 'Password reset.';
  }

  Future<LaravelUser> updateProfile({
    required String name,
    required String email,
  }) async {
    final json = await _request('PATCH', '/api/settings/profile', {
      'name': name,
      'email': email,
    });
    return LaravelUser.fromJson((json['user'] as Map<String, dynamic>?) ?? const {});
  }

  Future<void> deleteAccount(String password) async {
    await _request('DELETE', '/api/settings/profile', {'password': password});
    await tokenStore.clear();
  }

  Future<void> updatePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _request('PUT', '/api/settings/password', {
      'current_password': currentPassword,
      'password': password,
      'password_confirmation': passwordConfirmation,
    });
  }

  Future<String> updateAppearance(String appearance) async {
    final json = await _request('PUT', '/api/settings/appearance', {
      'appearance': appearance,
    });
    return json['appearance']?.toString() ?? appearance;
  }

  Future<Map<String, dynamic>> twoFactorStatus() =>
      _request('GET', '/api/settings/two-factor');

  Future<TwoFactorSetup> enableTwoFactor() async {
    final json = await _request('POST', '/api/user/two-factor-authentication');
    return TwoFactorSetup.fromJson(json);
  }

  Future<void> confirmTwoFactor(String code) async {
    await _request('POST', '/api/user/confirmed-two-factor-authentication', {
      'code': code,
    });
  }

  Future<void> disableTwoFactor() async {
    await _request('DELETE', '/api/user/two-factor-authentication');
  }

  Future<List<String>> recoveryCodes() async {
    final json = await _request('GET', '/api/user/two-factor-recovery-codes');
    return ((json['recovery_codes'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
  }

  Future<List<String>> regenerateRecoveryCodes() async {
    final json = await _request('POST', '/api/user/two-factor-recovery-codes');
    return ((json['recovery_codes'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
  }

  Future<List<LaravelTeam>> listTeams() async {
    final json = await _request('GET', '/api/teams');
    return ((json['teams'] as List?) ?? const [])
        .map((e) => LaravelTeam.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<LaravelTeam> createTeam(String name) async {
    final json = await _request('POST', '/api/teams', {'name': name});
    return LaravelTeam.fromJson((json['team'] as Map<String, dynamic>?) ?? const {});
  }

  Future<void> renameTeam(int teamId, String name) async {
    await _request('PUT', '/api/teams/$teamId', {'name': name});
  }

  Future<void> deleteTeam(int teamId) async {
    await _request('DELETE', '/api/teams/$teamId');
  }

  Future<void> switchCurrentTeam(int teamId) async {
    await _request('PUT', '/api/current-team', {'team_id': teamId});
  }

  Future<List<LaravelApiToken>> listApiTokens() async {
    final json = await _request('GET', '/api/user/api-tokens');
    return ((json['tokens'] as List?) ?? const [])
        .map((e) => LaravelApiToken.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<LaravelApiToken> createApiToken({
    required String name,
    List<String> abilities = const ['create', 'read', 'update', 'delete'],
  }) async {
    final json = await _request('POST', '/api/user/api-tokens', {
      'name': name,
      'abilities': abilities,
    });
    return LaravelApiToken.fromJson(json);
  }

  Future<void> revokeApiToken(int tokenId) async {
    await _request('DELETE', '/api/user/api-tokens/$tokenId');
  }

  void dispose() => _http.close();
}
