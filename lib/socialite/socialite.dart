/// Laravel Socialite ported to Dart (OAuth2 Social Authentication for GitHub, Google, Facebook, Twitter, LinkedIn, GitLab, Bitbucket).
library;

import 'dart:async';
import 'dart:convert';

import '../illuminate/http/http.dart';
import '../illuminate/session/session.dart';
import '../illuminate/support/support.dart';

/// Normalized OAuth2 user returned by Socialite (`Laravel\Socialite\Two\User`).
class SocialiteUser {
  final String id;
  final String? nickname;
  final String? name;
  final String? email;
  final String? avatar;
  final String token;
  final String? refreshToken;
  final int? expiresIn;
  final Map<String, dynamic> raw;

  const SocialiteUser({
    required this.id,
    this.nickname,
    this.name,
    this.email,
    this.avatar,
    required this.token,
    this.refreshToken,
    this.expiresIn,
    this.raw = const {},
  });
}

class InvalidStateException implements Exception {
  final String message;
  InvalidStateException([this.message = 'Invalid OAuth state parameter.']);
  @override
  String toString() => 'InvalidStateException: $message';
}

/// Base OAuth2 Provider (`Laravel\Socialite\Two\AbstractProvider`).
abstract class AbstractSocialiteProvider {
  final String clientId;
  final String clientSecret;
  final String redirectUrl;
  final HttpClientManager http;

  final List<String> _scopes = [];
  final Map<String, String> _parameters = {};
  bool _stateless = false;
  String scopeSeparator = ' ';

  AbstractSocialiteProvider({
    required this.clientId,
    required this.clientSecret,
    required this.redirectUrl,
    HttpClientManager? http,
    List<String> defaultScopes = const [],
  }) : http = http ?? HttpClientManager() {
    _scopes.addAll(defaultScopes);
  }

  String getAuthUrl(String state);
  String getTokenUrl();
  Future<Map<String, dynamic>> getUserByToken(String token);
  SocialiteUser mapUserToObject(Map<String, dynamic> user, String token,
      {String? refreshToken, int? expiresIn});

  AbstractSocialiteProvider scopes(List<String> scopes) {
    _scopes.addAll(scopes);
    return this;
  }

  AbstractSocialiteProvider setScopes(List<String> scopes) {
    _scopes
      ..clear()
      ..addAll(scopes);
    return this;
  }

  AbstractSocialiteProvider withParams(Map<String, String> params) {
    _parameters.addAll(params);
    return this;
  }

  AbstractSocialiteProvider stateless([bool value = true]) {
    _stateless = value;
    return this;
  }

  String buildAuthUrlFromBase(String url, String state) {
    final query = <String, String>{
      'client_id': clientId,
      'redirect_uri': redirectUrl,
      'scope': _scopes.join(scopeSeparator),
      'response_type': 'code',
      if (!_stateless) 'state': state,
      ..._parameters,
    };
    return Uri.parse(url).replace(queryParameters: query).toString();
  }

  /// Generate a [RedirectResponse] to the provider's OAuth2 consent screen.
  RedirectResponse redirect([Request? request]) {
    final state = Str.random(40);
    if (!_stateless && request?.session is SessionStore) {
      (request!.session as SessionStore).put('state', state);
    }
    return RedirectResponse(getAuthUrl(state));
  }

  /// Complete the OAuth2 callback and return the normalized [SocialiteUser].
  Future<SocialiteUser> user(Request request) async {
    if (!_stateless) {
      final reqState = request.input('state')?.toString();
      final store = request.session is SessionStore
          ? (request.session as SessionStore)
          : null;
      final sessionState = store?.get('state')?.toString();
      if (reqState == null || reqState.isEmpty || reqState != sessionState) {
        throw InvalidStateException();
      }
      store?.forget('state');
    }

    final code = request.input('code')?.toString();
    if (code == null || code.isEmpty) {
      throw StateError('Missing OAuth authorization code.');
    }

    final tokenData = await getAccessTokenResponse(code);
    final token = tokenData['access_token']?.toString() ?? '';
    final refreshToken = tokenData['refresh_token']?.toString();
    final expiresIn = (tokenData['expires_in'] as num?)?.toInt();

    return userFromToken(
      token,
      refreshToken: refreshToken,
      expiresIn: expiresIn,
    );
  }

  Future<SocialiteUser> userFromToken(
    String token, {
    String? refreshToken,
    int? expiresIn,
  }) async {
    final rawUser = await getUserByToken(token);
    return mapUserToObject(
      rawUser,
      token,
      refreshToken: refreshToken,
      expiresIn: expiresIn,
    );
  }

  Future<Map<String, dynamic>> getAccessTokenResponse(String code) async {
    final resp = await http
        .withHeaders({'Accept': 'application/json'})
        .post(getTokenUrl(), {
      'grant_type': 'authorization_code',
      'client_id': clientId,
      'client_secret': clientSecret,
      'code': code,
      'redirect_uri': redirectUrl,
    });
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }
}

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

/// Socialite Manager (`Laravel\Socialite\SocialiteManager`).
class SocialiteManager {
  final Map<String, AbstractSocialiteProvider Function()> _builders = {};

  void registerDriver(
      String name, AbstractSocialiteProvider Function() builder) {
    _builders[name] = builder;
  }

  AbstractSocialiteProvider driver(String name) {
    final builder = _builders[name];
    if (builder == null) {
      throw StateError('Socialite driver [$name] is not configured.');
    }
    return builder();
  }
}
