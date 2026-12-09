part of '../socialite.dart';

/// LinkedIn OpenID OAuth2 Provider.
class LinkedInProvider extends AbstractSocialiteProvider {
  LinkedInProvider({
    required super.clientId,
    required super.clientSecret,
    required super.redirectUrl,
    super.http,
  }) : super(defaultScopes: const ['openid', 'profile', 'email']);

  @override
  String getAuthUrl(String state) =>
      buildAuthUrlFromBase('https://www.linkedin.com/oauth/v2/authorization', state);

  @override
  String getTokenUrl() => 'https://www.linkedin.com/oauth/v2/accessToken';

  @override
  Future<Map<String, dynamic>> getUserByToken(String token) async {
    final resp = await http
        .withToken(token)
        .get('https://api.linkedin.com/v2/userinfo');
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  @override
  SocialiteUser mapUserToObject(Map<String, dynamic> user, String token,
      {String? refreshToken, int? expiresIn}) {
    return SocialiteUser(
      id: user['sub'].toString(),
      name: user['name']?.toString(),
      email: user['email']?.toString(),
      avatar: user['picture']?.toString(),
      token: token,
      refreshToken: refreshToken,
      expiresIn: expiresIn,
      raw: user,
    );
  }
}
