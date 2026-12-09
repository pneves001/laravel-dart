part of '../socialite.dart';

/// GitLab OAuth2 Provider.
class GitLabProvider extends AbstractSocialiteProvider {
  GitLabProvider({
    required super.clientId,
    required super.clientSecret,
    required super.redirectUrl,
    super.http,
  }) : super(defaultScopes: const ['read_user']);

  @override
  String getAuthUrl(String state) =>
      buildAuthUrlFromBase('https://gitlab.com/oauth/authorize', state);

  @override
  String getTokenUrl() => 'https://gitlab.com/oauth/token';

  @override
  Future<Map<String, dynamic>> getUserByToken(String token) async {
    final resp = await http.withToken(token).get('https://gitlab.com/api/v4/user');
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  @override
  SocialiteUser mapUserToObject(Map<String, dynamic> user, String token,
      {String? refreshToken, int? expiresIn}) {
    return SocialiteUser(
      id: user['id'].toString(),
      nickname: user['username']?.toString(),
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
