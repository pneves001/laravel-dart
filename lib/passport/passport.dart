/// Laravel Passport ported to Dart (OAuth2 Authorization Server, Personal Access Tokens, JWTs, Scopes, Routes).
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../illuminate/auth/auth.dart';
import '../illuminate/contracts/contracts.dart';
import '../illuminate/database/database.dart';
import '../illuminate/http/http.dart';
import '../illuminate/routing/routing.dart';
import '../illuminate/support/support.dart';

/// Migration creating Passport's OAuth2 tables.
class CreateOauthTablesMigration extends Migration {
  @override
  String get name => '2016_06_01_000001_create_oauth_tables';

  @override
  Future<void> up(SchemaBuilder schema) async {
    await schema.createAsync('oauth_clients', (table) {
      table.id();
      table.foreignId('user_id').nullable().index();
      table.string('name');
      table.string('secret', 100).nullable();
      table.string('provider').nullable();
      table.text('redirect');
      table.boolean('personal_access_client');
      table.boolean('password_client');
      table.boolean('revoked');
      table.timestamps();
    });

    await schema.createAsync('oauth_personal_access_clients', (table) {
      table.id();
      table.foreignId('client_id').index();
      table.timestamps();
    });

    await schema.createAsync('oauth_auth_codes', (table) {
      table.string('id', 100).primary();
      table.foreignId('user_id').index();
      table.foreignId('client_id');
      table.text('scopes').nullable();
      table.string('code_challenge').nullable();
      table.string('code_challenge_method', 16).nullable();
      table.boolean('revoked');
      table.timestamp('expires_at').nullable();
    });

    await schema.createAsync('oauth_access_tokens', (table) {
      table.string('id', 100).primary();
      table.foreignId('user_id').nullable().index();
      table.foreignId('client_id');
      table.string('name').nullable();
      table.text('scopes').nullable();
      table.boolean('revoked');
      table.timestamps();
      table.timestamp('expires_at').nullable();
    });

    await schema.createAsync('oauth_refresh_tokens', (table) {
      table.string('id', 100).primary();
      table.string('access_token_id', 100).index();
      table.boolean('revoked');
      table.timestamp('expires_at').nullable();
    });
  }

  @override
  Future<void> down(SchemaBuilder schema) async {
    await schema.dropIfExistsAsync('oauth_refresh_tokens');
    await schema.dropIfExistsAsync('oauth_access_tokens');
    await schema.dropIfExistsAsync('oauth_auth_codes');
    await schema.dropIfExistsAsync('oauth_personal_access_clients');
    await schema.dropIfExistsAsync('oauth_clients');
  }
}

/// Represents an OAuth2 client record.
class OAuthClient {
  final int id;
  final int? userId;
  final String name;
  final String? secret;
  final String redirect;
  final bool personalAccessClient;
  final bool passwordClient;
  final bool revoked;

  const OAuthClient({
    required this.id,
    this.userId,
    required this.name,
    this.secret,
    required this.redirect,
    this.personalAccessClient = false,
    this.passwordClient = false,
    this.revoked = false,
  });

  factory OAuthClient.fromRow(Map<String, dynamic> row) => OAuthClient(
        id: (row['id'] as num).toInt(),
        userId: (row['user_id'] as num?)?.toInt(),
        name: row['name'] as String,
        secret: row['secret']?.toString(),
        redirect: row['redirect']?.toString() ?? '',
        personalAccessClient: row['personal_access_client'] == 1 ||
            row['personal_access_client'] == true,
        passwordClient:
            row['password_client'] == 1 || row['password_client'] == true,
        revoked: row['revoked'] == 1 || row['revoked'] == true,
      );

  bool get confidential => secret != null && secret!.isNotEmpty;
}

/// Represents a persisted OAuth2 access token record.
class OAuthToken {
  final String id;
  final int? userId;
  final int clientId;
  final String? name;
  final List<String> scopes;
  final bool revoked;
  final DateTime? expiresAt;

  const OAuthToken({
    required this.id,
    this.userId,
    required this.clientId,
    this.name,
    this.scopes = const [],
    this.revoked = false,
    this.expiresAt,
  });

  factory OAuthToken.fromRow(Map<String, dynamic> row) {
    final rawScopes = row['scopes']?.toString() ?? '[]';
    final scopes = (jsonDecode(rawScopes) as List).cast<String>();
    final exp = row['expires_at']?.toString();
    return OAuthToken(
      id: row['id'] as String,
      userId: (row['user_id'] as num?)?.toInt(),
      clientId: (row['client_id'] as num).toInt(),
      name: row['name']?.toString(),
      scopes: scopes,
      revoked: row['revoked'] == 1 || row['revoked'] == true,
      expiresAt: exp != null ? DateTime.tryParse(exp) : null,
    );
  }

  bool get isExpired =>
      expiresAt != null && DateTime.now().isAfter(expiresAt!);

  bool can(String scope) => scopes.contains('*') || scopes.contains(scope);
  bool cant(String scope) => !can(scope);
}

/// Returned when creating a Personal Access Token (`user.createToken(...)`).
class PersonalAccessTokenResult {
  final String accessToken;
  final OAuthToken token;

  const PersonalAccessTokenResult({
    required this.accessToken,
    required this.token,
  });
}

/// Global Passport configuration & JWT utilities (`Laravel\Passport\Passport`).
class Passport {
  Passport._();

  static Duration tokensExpireIn = const Duration(days: 365);
  static Duration refreshTokensExpireIn = const Duration(days: 365);
  static Duration personalAccessTokensExpireIn = const Duration(days: 365);
  static Map<String, String> definedScopes = {};
  static String signingSecret = Str.random(64);
  static bool allowPlainPkce = false;

  static void tokensCan(Map<String, String> scopes) {
    definedScopes = Map<String, String>.from(scopes);
  }

  static List<String> scopeIds() => definedScopes.keys.toList();

  /// Sign an HS256 JWT matching OAuth2 bearer token format.
  static String issueJwt({
    required String jti,
    required int clientId,
    int? userId,
    required List<String> scopes,
    required DateTime expiresAt,
    String? secret,
  }) {
    final header = _b64Url(jsonEncode({'alg': 'HS256', 'typ': 'JWT'}));
    final iat = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final exp = expiresAt.millisecondsSinceEpoch ~/ 1000;
    final payload = _b64Url(jsonEncode({
      'aud': clientId.toString(),
      'jti': jti,
      'iat': iat,
      'nbf': iat,
      'exp': exp,
      if (userId != null) 'sub': userId.toString(),
      'scopes': scopes,
    }));
    final signingInput = '$header.$payload';
    final sig = _hmacSha256B64Url(signingInput, secret ?? signingSecret);
    return '$signingInput.$sig';
  }

  /// Verify and decode an HS256 JWT; returns null if invalid or expired.
  static Map<String, dynamic>? verifyJwt(String jwt, {String? secret}) {
    final parts = jwt.split('.');
    if (parts.length != 3) return null;
    final expectedSig =
        _hmacSha256B64Url('${parts[0]}.${parts[1]}', secret ?? signingSecret);
    if (!_constantTimeEquals(expectedSig, parts[2])) return null;

    try {
      final padded = _padB64(parts[1]);
      final claims =
          jsonDecode(utf8.decode(base64Url.decode(padded))) as Map<String, dynamic>;
      final exp = (claims['exp'] as num?)?.toInt();
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (exp != null && now >= exp) return null;
      return claims;
    } catch (_) {
      return null;
    }
  }

  static String _b64Url(String input) =>
      base64Url.encode(utf8.encode(input)).replaceAll('=', '');

  static String _hmacSha256B64Url(String input, String secret) {
    final hmac = Hmac(sha256, utf8.encode(secret));
    final digest = hmac.convert(utf8.encode(input));
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  static String _padB64(String s) {
    final rem = s.length % 4;
    return rem == 0 ? s : s + ('=' * (4 - rem));
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Register Passport OAuth2 HTTP endpoints on [router].
  static void routes(
    Router router, {
    required PassportService service,
    String prefix = 'oauth',
  }) {
    router.prefix(prefix).group(() {
      router.post('/token', (Request req) async {
        final result = await service.issueToken(req.all());
        return JsonResponse(result);
      });

      router.get('/authorize', (Request req) async {
        final user = req.user();
        if (user is! Authenticatable) {
          throw AuthenticationException('User must be authenticated to authorize.');
        }
        final clientId = req.integer('client_id');
        final client = await service.findClient(clientId);
        if (client == null) {
          throw HttpException(400, 'Invalid OAuth client.');
        }
        final redirect = req.string('redirect_uri');
        final allowedRedirects =
            client.redirect.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty);
        if (redirect.isEmpty || !allowedRedirects.contains(redirect)) {
          throw HttpException(400, 'Invalid redirect_uri for OAuth client.');
        }

        final code = await service.createAuthorizationCode(
          userId: (user.getAuthIdentifier() as num).toInt(),
          clientId: clientId,
          scopes: req.string('scope').split(' ').where((s) => s.isNotEmpty).toList(),
          codeChallenge: req.input('code_challenge')?.toString(),
          codeChallengeMethod: req.input('code_challenge_method')?.toString(),
        );
        final state = req.string('state');
        final parsed = Uri.parse(redirect);
        final target = parsed.replace(queryParameters: {
          ...parsed.queryParameters,
          'code': code,
          if (state.isNotEmpty) 'state': state,
        }).toString();
        return RedirectResponse(target);
      });

      router.get('/clients', (Request req) async {
        final user = req.user();
        if (user is! Authenticatable) {
          throw AuthenticationException();
        }
        final uid = (user.getAuthIdentifier() as num).toInt();
        final clients = await service.forUser(uid);
        return JsonResponse(clients
            .map((c) => {
                  'id': c.id,
                  'name': c.name,
                  'redirect': c.redirect,
                  'personal_access_client': c.personalAccessClient,
                  'password_client': c.passwordClient,
                })
            .toList());
      });

      router.post('/clients', (Request req) async {
        final user = req.user();
        if (user is! Authenticatable) {
          throw AuthenticationException();
        }
        final uid = (user.getAuthIdentifier() as num).toInt();
        final client = await service.createClient(
          userId: uid,
          name: req.string('name', 'OAuth Client'),
          redirect: req.string('redirect', 'http://localhost'),
        );
        return JsonResponse({
          'id': client.id,
          'name': client.name,
          'secret': client.secret,
          'redirect': client.redirect,
        }, 201);
      });

      router.post('/personal-access-tokens', (Request req) async {
        final user = req.user();
        if (user is! Authenticatable) {
          throw AuthenticationException();
        }
        final uid = (user.getAuthIdentifier() as num).toInt();
        final scopes =
            (req.input('scopes') as List?)?.cast<String>() ?? const <String>[];
        final res = await service.createPersonalAccessToken(
          userId: uid,
          name: req.string('name', 'Personal Access Token'),
          scopes: scopes,
        );
        return JsonResponse({
          'accessToken': res.accessToken,
          'token': {'id': res.token.id, 'name': res.token.name, 'scopes': res.token.scopes},
        }, 201);
      });
    });
  }
}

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

/// Auth Guard verifying Passport OAuth2 bearer JWT tokens (`passport` driver).
class PassportTokenGuard implements GuardContract {
  final PassportService passport;
  final Request request;
  Authenticatable? _user;
  OAuthToken? _token;

  PassportTokenGuard(this.passport, this.request);

  OAuthToken? get currentToken => _token;

  @override
  Future<bool> check() async => (await user()) != null;

  @override
  Future<bool> guest() async => !(await check());

  @override
  Future<bool> hasUser() async => _user != null;

  @override
  Future<Authenticatable?> user() async {
    if (_user != null) return _user;
    final bearer = request.bearerToken();
    if (bearer == null || bearer.isEmpty) return null;
    final resolved = await passport.validateBearerToken(bearer);
    if (resolved == null) return null;
    _token = resolved.token;
    _user = resolved.user;
    if (_user != null) {
      request.userResolver = () => _user;
    }
    return _user;
  }

  @override
  Future<dynamic> id() async => (await user())?.getAuthIdentifier();

  @override
  Future<bool> validate([Map<String, dynamic> credentials = const {}]) async {
    final token = credentials['token']?.toString();
    if (token == null) return false;
    return (await passport.validateBearerToken(token)) != null;
  }

  @override
  void setUser(Authenticatable user) => _user = user;
}

/// Scope-checking middleware (`Laravel\Passport\Http\Middleware\CheckScopes`).
class CheckScopes implements HttpMiddleware {
  final PassportService passport;
  final List<String> requiredScopes;
  final bool requireAll;

  CheckScopes(this.passport, this.requiredScopes, {this.requireAll = true});

  @override
  Future<dynamic> handle(
    dynamic request,
    FutureOr<dynamic> Function(dynamic request) next,
  ) async {
    if (request is! Request) return next(request);
    final bearer = request.bearerToken();
    if (bearer == null) throw AuthenticationException();
    final resolved = await passport.validateBearerToken(bearer);
    if (resolved == null) throw AuthenticationException();

    final token = resolved.token;
    final ok = requireAll
        ? requiredScopes.every(token.can)
        : requiredScopes.any(token.can);
    if (!ok) {
      throw AuthorizationException('Invalid scope(s) provided.');
    }
    if (resolved.user != null) {
      request.userResolver = () => resolved.user;
    }
    return next(request);
  }
}
