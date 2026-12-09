part of '../socialite.dart';

/// Facebook OAuth2 Provider.
class FacebookProvider extends AbstractSocialiteProvider {
  FacebookProvider({
    required super.clientId,
    required super.clientSecret,
    required super.redirectUrl,
    super.http,
  }) : super(defaultScopes: const ['email']) {
    scopeSeparator = ',';
  }

  @override
  String getAuthUrl(String state) =>
      buildAuthUrlFromBase('https://www.facebook.com/v19.0/dialog/oauth', state);

  @override
  String getTokenUrl() => 'https://graph.facebook.com/v19.0/oauth/access_token';

  @override
  Future<Map<String, dynamic>> getUserByToken(String token) async {
    final resp = await http.withToken(token).get(
        'https://graph.facebook.com/v19.0/me?fields=id,name,email,picture');
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  @override
  SocialiteUser mapUserToObject(Map<String, dynamic> user, String token,
      {String? refreshToken, int? expiresIn}) {
    return SocialiteUser(
      id: user['id'].toString(),
      name: user['name']?.toString(),
      email: user['email']?.toString(),
      token: token,
      refreshToken: refreshToken,
      expiresIn: expiresIn,
      raw: user,
    );
  }
}
