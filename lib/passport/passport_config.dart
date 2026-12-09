part of 'passport.dart';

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
