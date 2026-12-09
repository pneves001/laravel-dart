part of '../passport.dart';

/// Represents an OAuth2 client record.
class OAuthClient {
  final int id;
  final int? userId;
  final String name;
  final String? secret;
  final String redirect;
  final bool personalAccessClient;
  final bool passwordClient;
  final bool revoked;

  const OAuthClient({
    required this.id,
    this.userId,
    required this.name,
    this.secret,
    required this.redirect,
    this.personalAccessClient = false,
    this.passwordClient = false,
    this.revoked = false,
  });

  factory OAuthClient.fromRow(Map<String, dynamic> row) => OAuthClient(
        id: (row['id'] as num).toInt(),
        userId: (row['user_id'] as num?)?.toInt(),
        name: row['name'] as String,
        secret: row['secret']?.toString(),
        redirect: row['redirect']?.toString() ?? '',
        personalAccessClient: row['personal_access_client'] == 1 ||
            row['personal_access_client'] == true,
        passwordClient:
            row['password_client'] == 1 || row['password_client'] == true,
        revoked: row['revoked'] == 1 || row['revoked'] == true,
      );

  bool get confidential => secret != null && secret!.isNotEmpty;
}
