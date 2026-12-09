part of 'passport.dart';

/// Core Passport OAuth2 service handling clients, grants, personal access tokens, and verification.
class PassportService {
  final DatabaseConnection connection;
  final HasherContract hasher;
  final UserProvider? userProvider;

  PassportService(this.connection, this.hasher, {this.userProvider});

  Future<OAuthClient> createClient({
    int? userId,
    required String name,
    required String redirect,
    bool personalAccess = false,
    bool password = false,
    bool confidential = true,
  }) async {
    final secret = confidential ? Str.random(40) : null;
    final now = DateTime.now().toIso8601String();
    final id = await connection.table('oauth_clients').insertAsync({
      'user_id': userId,
      'name': name,
      'secret': secret,
      'provider': 'users',
      'redirect': redirect,
      'personal_access_client': personalAccess ? 1 : 0,
      'password_client': password ? 1 : 0,
      'revoked': 0,
      'created_at': now,
      'updated_at': now,
    });

    if (personalAccess) {
      await connection.table('oauth_personal_access_clients').insertAsync({
        'client_id': id,
        'created_at': now,
        'updated_at': now,
      });
    }

    return OAuthClient(
      id: id,
      userId: userId,
      name: name,
      secret: secret,
      redirect: redirect,
      personalAccessClient: personalAccess,
      passwordClient: password,
    );
  }

  Future<OAuthClient?> findClient(int id) async {
    final row = await connection
        .table('oauth_clients')
        .where('id', id)
        .where('revoked', 0)
        .firstAsync();
    return row == null ? null : OAuthClient.fromRow(row);
  }

  Future<List<OAuthClient>> forUser(int? userId) async {
    final q = connection.table('oauth_clients').where('revoked', 0);
    if (userId != null) q.where('user_id', userId);
    final rows = await q.getAsync();
    return rows.map(OAuthClient.fromRow).toList();
  }

  Future<OAuthClient> ensurePersonalAccessClient() async {
    final row = await connection
        .table('oauth_personal_access_clients')
        .orderBy('id', 'asc')
        .firstAsync();
    if (row != null) {
      final client = await findClient((row['client_id'] as num).toInt());
      if (client != null) return client;
    }
    return createClient(
      name: 'Laravel Personal Access Client',
      redirect: 'http://localhost',
      personalAccess: true,
      confidential: false,
    );
  }

  /// Create a Personal Access Token (`user.createToken(...)`).
  Future<PersonalAccessTokenResult> createPersonalAccessToken({
    required int userId,
    required String name,
    List<String> scopes = const [],
  }) async {
    final client = await ensurePersonalAccessClient();
    final expiresAt = DateTime.now().add(Passport.personalAccessTokensExpireIn);
    final tokenId = Str.random(80);
    final now = DateTime.now().toIso8601String();

    await connection.table('oauth_access_tokens').insertAsync({
      'id': tokenId,
      'user_id': userId,
      'client_id': client.id,
      'name': name,
      'scopes': jsonEncode(scopes),
      'revoked': 0,
      'created_at': now,
      'updated_at': now,
      'expires_at': expiresAt.toIso8601String(),
    });

    final jwt = Passport.issueJwt(
      jti: tokenId,
      clientId: client.id,
      userId: userId,
      scopes: scopes,
      expiresAt: expiresAt,
    );

    return PersonalAccessTokenResult(
      accessToken: jwt,
      token: OAuthToken(
        id: tokenId,
        userId: userId,
        clientId: client.id,
        name: name,
        scopes: scopes,
        expiresAt: expiresAt,
      ),
    );
  }

  Future<String> createAuthorizationCode({
    required int userId,
    required int clientId,
    List<String> scopes = const [],
    String? codeChallenge,
    String? codeChallengeMethod,
  }) async {
    final code = Str.random(64);
    final expiresAt = DateTime.now().add(const Duration(minutes: 10));
    await connection.table('oauth_auth_codes').insertAsync({
      'id': code,
      'user_id': userId,
      'client_id': clientId,
      'scopes': jsonEncode(scopes),
      'code_challenge': codeChallenge,
      'code_challenge_method': codeChallengeMethod,
      'revoked': 0,
      'expires_at': expiresAt.toIso8601String(),
    });
    return code;
  }

  /// Issue an OAuth2 token response (`authorization_code`, `client_credentials`, `password`, `refresh_token`).
  Future<Map<String, dynamic>> issueToken(Map<String, dynamic> params) async {
    final grantType = params['grant_type']?.toString();
    final clientId = int.tryParse(params['client_id']?.toString() ?? '');
    if (clientId == null) {
      throw HttpException(400, 'Invalid client_id.');
    }
    final client = await findClient(clientId);
    if (client == null) {
      throw HttpException(401, 'Client authentication failed.');
    }
    if (client.confidential && params['client_secret'] != client.secret) {
      throw HttpException(401, 'Client authentication failed.');
    }

    int? userId;
    var scopes = (params['scope']?.toString() ?? '')
        .split(' ')
        .where((s) => s.isNotEmpty)
        .toList();

    switch (grantType) {
      case 'client_credentials':
        userId = null;
      case 'password':
        if (!client.passwordClient) {
          throw HttpException(400, 'Client is not authorized for password grant.');
        }
        if (userProvider == null) {
          throw HttpException(500, 'No UserProvider configured for Passport.');
        }
        final user = await userProvider!.retrieveByCredentials({
          'email': params['username'],
        });
        if (user == null ||
            !(await userProvider!.validateCredentials(user, {
              'password': params['password'],
            }))) {
          throw HttpException(401, 'Invalid user credentials.');
        }
        userId = (user.getAuthIdentifier() as num).toInt();
      case 'authorization_code':
        final code = params['code']?.toString();
        if (code == null) throw HttpException(400, 'Missing authorization code.');
        final codeRow = await connection
            .table('oauth_auth_codes')
            .where('id', code)
            .where('client_id', client.id)
            .where('revoked', 0)
            .firstAsync();
        if (codeRow == null) {
          throw HttpException(400, 'Authorization code is invalid.');
        }
        final codeExp = DateTime.tryParse(codeRow['expires_at']?.toString() ?? '');
        if (codeExp != null && DateTime.now().isAfter(codeExp)) {
          throw HttpException(400, 'Authorization code has expired.');
        }
        final reqRedirect = params['redirect_uri']?.toString();
        if (reqRedirect != null && reqRedirect.isNotEmpty) {
          final allowedRedirects =
              client.redirect.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty);
          if (!allowedRedirects.contains(reqRedirect)) {
            throw HttpException(400, 'redirect_uri does not match registered client.');
          }
        }
        final challenge = codeRow['code_challenge']?.toString();
        if (challenge != null && challenge.isNotEmpty) {
          final verifier = params['code_verifier']?.toString() ?? '';
          final method = codeRow['code_challenge_method']?.toString() ?? 'plain';
          if (method != 'S256' && !Passport.allowPlainPkce) {
            throw HttpException(400, 'PKCE code_challenge_method must be S256.');
          }
          final computed = method == 'S256'
              ? base64Url
                  .encode(sha256.convert(utf8.encode(verifier)).bytes)
                  .replaceAll('=', '')
              : verifier;
          if (computed != challenge) {
            throw HttpException(400, 'PKCE code_verifier mismatch.');
          }
        }
        await connection
            .table('oauth_auth_codes')
            .where('id', code)
            .updateAsync({'revoked': 1});
        userId = (codeRow['user_id'] as num).toInt();
        scopes = (jsonDecode(codeRow['scopes'] as String) as List).cast<String>();
      case 'refresh_token':
        final rt = params['refresh_token']?.toString();
        if (rt == null) throw HttpException(400, 'Missing refresh_token.');
        final rtRow = await connection
            .table('oauth_refresh_tokens')
            .where('id', rt)
            .where('revoked', 0)
            .firstAsync();
        if (rtRow == null) throw HttpException(401, 'Invalid refresh token.');
        final rtExp = DateTime.tryParse(rtRow['expires_at']?.toString() ?? '');
        if (rtExp != null && DateTime.now().isAfter(rtExp)) {
          throw HttpException(401, 'Refresh token has expired.');
        }
        final oldTokenId = rtRow['access_token_id'] as String;
        final oldToken = await findAccessToken(oldTokenId);
        if (oldToken == null || oldToken.clientId != client.id) {
          throw HttpException(401, 'Invalid refresh token.');
        }
        await revokeAccessToken(oldTokenId);
        await connection
            .table('oauth_refresh_tokens')
            .where('id', rt)
            .updateAsync({'revoked': 1});
        userId = oldToken.userId;
        scopes = oldToken.scopes;
      default:
        throw HttpException(400, 'Unsupported grant_type [$grantType].');
    }

    return _mintTokenPair(clientId: client.id, userId: userId, scopes: scopes, includeRefresh: grantType != 'client_credentials');
  }

  Future<Map<String, dynamic>> _mintTokenPair({
    required int clientId,
    int? userId,
    required List<String> scopes,
    bool includeRefresh = true,
  }) async {
    final tokenId = Str.random(80);
    final expiresAt = DateTime.now().add(Passport.tokensExpireIn);
    final now = DateTime.now().toIso8601String();

    await connection.table('oauth_access_tokens').insertAsync({
      'id': tokenId,
      'user_id': userId,
      'client_id': clientId,
      'name': null,
      'scopes': jsonEncode(scopes),
      'revoked': 0,
      'created_at': now,
      'updated_at': now,
      'expires_at': expiresAt.toIso8601String(),
    });

    final jwt = Passport.issueJwt(
      jti: tokenId,
      clientId: clientId,
      userId: userId,
      scopes: scopes,
      expiresAt: expiresAt,
    );

    String? refreshId;
    if (includeRefresh) {
      refreshId = Str.random(80);
      await connection.table('oauth_refresh_tokens').insertAsync({
        'id': refreshId,
        'access_token_id': tokenId,
        'revoked': 0,
        'expires_at':
            DateTime.now().add(Passport.refreshTokensExpireIn).toIso8601String(),
      });
    }

    return {
      'token_type': 'Bearer',
      'expires_in': Passport.tokensExpireIn.inSeconds,
      'access_token': jwt,
      if (refreshId != null) 'refresh_token': refreshId,
    };
  }

  Future<OAuthToken?> findAccessToken(String tokenId) async {
    final row = await connection
        .table('oauth_access_tokens')
        .where('id', tokenId)
        .firstAsync();
    return row == null ? null : OAuthToken.fromRow(row);
  }

  Future<void> revokeAccessToken(String tokenId) async {
    await connection
        .table('oauth_access_tokens')
        .where('id', tokenId)
        .updateAsync({'revoked': 1});
  }

  /// Validate a bearer JWT against signature + database revocation status.
  Future<({OAuthToken token, Authenticatable? user})?> validateBearerToken(
      String bearerJwt) async {
    final claims = Passport.verifyJwt(bearerJwt);
    if (claims == null) return null;
    final jti = claims['jti']?.toString();
    if (jti == null) return null;
    final token = await findAccessToken(jti);
    if (token == null || token.revoked || token.isExpired) return null;

    Authenticatable? user;
    if (token.userId != null && userProvider != null) {
      user = await userProvider!.retrieveById(token.userId);
    }
    return (token: token, user: user);
  }
}
