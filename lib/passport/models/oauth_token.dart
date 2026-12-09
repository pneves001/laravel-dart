part of '../passport.dart';

/// Represents a persisted OAuth2 access token record.
class OAuthToken {
  final String id;
  final int? userId;
  final int clientId;
  final String? name;
  final List<String> scopes;
  final bool revoked;
  final DateTime? expiresAt;

  const OAuthToken({
    required this.id,
    this.userId,
    required this.clientId,
    this.name,
    this.scopes = const [],
    this.revoked = false,
    this.expiresAt,
  });

  factory OAuthToken.fromRow(Map<String, dynamic> row) {
    final rawScopes = row['scopes']?.toString() ?? '[]';
    final scopes = (jsonDecode(rawScopes) as List).cast<String>();
    final exp = row['expires_at']?.toString();
    return OAuthToken(
      id: row['id'] as String,
      userId: (row['user_id'] as num?)?.toInt(),
      clientId: (row['client_id'] as num).toInt(),
      name: row['name']?.toString(),
      scopes: scopes,
      revoked: row['revoked'] == 1 || row['revoked'] == true,
      expiresAt: exp != null ? DateTime.tryParse(exp) : null,
    );
  }

  bool get isExpired =>
      expiresAt != null && DateTime.now().isAfter(expiresAt!);

  bool can(String scope) => scopes.contains('*') || scopes.contains(scope);
  bool cant(String scope) => !can(scope);
}

/// Returned when creating a Personal Access Token (`user.createToken(...)`).
class PersonalAccessTokenResult {
  final String accessToken;
  final OAuthToken token;

  const PersonalAccessTokenResult({
    required this.accessToken,
    required this.token,
  });
}
