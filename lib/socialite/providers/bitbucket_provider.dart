part of '../socialite.dart';

/// Bitbucket OAuth2 Provider.
class BitbucketProvider extends AbstractSocialiteProvider {
  BitbucketProvider({
    required super.clientId,
    required super.clientSecret,
    required super.redirectUrl,
    super.http,
  }) : super(defaultScopes: const ['account']);

  @override
  String getAuthUrl(String state) =>
      buildAuthUrlFromBase('https://bitbucket.org/site/oauth2/authorize', state);

  @override
  String getTokenUrl() => 'https://bitbucket.org/site/oauth2/access_token';

  @override
  Future<Map<String, dynamic>> getUserByToken(String token) async {
    final resp =
        await http.withToken(token).get('https://api.bitbucket.org/2.0/user');
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  @override
  SocialiteUser mapUserToObject(Map<String, dynamic> user, String token,
      {String? refreshToken, int? expiresIn}) {
    return SocialiteUser(
      id: user['uuid'].toString(),
      nickname: user['username']?.toString(),
      name: user['display_name']?.toString(),
      token: token,
      refreshToken: refreshToken,
      expiresIn: expiresIn,
      raw: user,
    );
  }
}
