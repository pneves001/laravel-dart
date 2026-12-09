part of '../socialite.dart';

/// Google OAuth2 Provider.
class GoogleProvider extends AbstractSocialiteProvider {
  GoogleProvider({
    required super.clientId,
    required super.clientSecret,
    required super.redirectUrl,
    super.http,
  }) : super(defaultScopes: const ['openid', 'profile', 'email']);

  @override
  String getAuthUrl(String state) =>
      buildAuthUrlFromBase('https://accounts.google.com/o/oauth2/auth', state);

  @override
  String getTokenUrl() => 'https://www.googleapis.com/oauth2/v4/token';

  @override
  Future<Map<String, dynamic>> getUserByToken(String token) async {
    final resp = await http
        .withToken(token)
        .get('https://www.googleapis.com/oauth2/v3/userinfo');
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  @override
  SocialiteUser mapUserToObject(Map<String, dynamic> user, String token,
      {String? refreshToken, int? expiresIn}) {
    return SocialiteUser(
      id: user['sub'].toString(),
      nickname: null,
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
