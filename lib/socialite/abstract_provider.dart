part of 'socialite.dart';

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
