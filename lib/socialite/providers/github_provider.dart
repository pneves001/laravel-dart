part of '../socialite.dart';

/// GitHub OAuth2 Provider.
class GitHubProvider extends AbstractSocialiteProvider {
  GitHubProvider({
    required super.clientId,
    required super.clientSecret,
    required super.redirectUrl,
    super.http,
  }) : super(defaultScopes: const ['user:email']);

  @override
  String getAuthUrl(String state) =>
      buildAuthUrlFromBase('https://github.com/login/oauth/authorize', state);

  @override
  String getTokenUrl() => 'https://github.com/login/oauth/access_token';

  @override
  Future<Map<String, dynamic>> getUserByToken(String token) async {
    final resp = await http.withHeaders({
      'Accept': 'application/vnd.github+json',
      'Authorization': 'Bearer $token',
    }).get('https://api.github.com/user');
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  @override
  SocialiteUser mapUserToObject(Map<String, dynamic> user, String token,
      {String? refreshToken, int? expiresIn}) {
    return SocialiteUser(
      id: user['id'].toString(),
      nickname: user['login']?.toString(),
      name: user['name']?.toString(),
      email: user['email']?.toString(),
      avatar: user['avatar_url']?.toString(),
      token: token,
      refreshToken: refreshToken,
      expiresIn: expiresIn,
      raw: user,
    );
  }
}
