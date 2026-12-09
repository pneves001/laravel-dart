part of '../socialite.dart';

/// X / Twitter OAuth2 Provider.
class TwitterProvider extends AbstractSocialiteProvider {
  TwitterProvider({
    required super.clientId,
    required super.clientSecret,
    required super.redirectUrl,
    super.http,
  }) : super(defaultScopes: const ['users.read', 'tweet.read']);

  @override
  String getAuthUrl(String state) =>
      buildAuthUrlFromBase('https://twitter.com/i/oauth2/authorize', state);

  @override
  String getTokenUrl() => 'https://api.twitter.com/2/oauth2/token';

  @override
  Future<Map<String, dynamic>> getUserByToken(String token) async {
    final resp = await http
        .withToken(token)
        .get('https://api.twitter.com/2/users/me?user.fields=profile_image_url');
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    return (decoded['data'] as Map<String, dynamic>?) ?? decoded;
  }

  @override
  SocialiteUser mapUserToObject(Map<String, dynamic> user, String token,
      {String? refreshToken, int? expiresIn}) {
    return SocialiteUser(
      id: user['id'].toString(),
      nickname: user['username']?.toString(),
      name: user['name']?.toString(),
      avatar: user['profile_image_url']?.toString(),
      token: token,
      refreshToken: refreshToken,
      expiresIn: expiresIn,
      raw: user,
    );
  }
}
