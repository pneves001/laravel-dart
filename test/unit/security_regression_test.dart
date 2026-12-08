import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:laravel_dart/app/models/user.dart';
import 'package:laravel_dart/bootstrap/app.dart';
import 'package:laravel_dart/database/migrations/migration_registry.dart';
import 'package:laravel_dart/laravel_dart.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart' as shelf;
import 'package:test/test.dart';

void main() {
  group('Security Audit Regression Suite', () {
    late Directory tempDir;
    late Application app;
    late LaravelTestCase tester;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('laravel_security_test_');
      Env.clear();
      Env.set('APP_ENV', 'testing');
      Env.set('APP_KEY', Encrypter.generateAppKey());
      Env.set('DB_DATABASE', ':memory:');
      Env.set('PBKDF2_ROUNDS', '1000');

      app = createApplication(tempDir.path);
      tester = LaravelTestCase(app);
      await tester.refreshDatabase([
        ...appMigrations(),
        CreateOauthTablesMigration(),
        CreateTelescopeEntriesMigration(),
        CreateCashierStripeTablesMigration(),
        CreateCashierPaddleTablesMigration(),
      ]);
    });

    tearDown(() {
      app.terminate();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'Passport blocks unauthenticated /oauth/clients, validates redirect_uri, expires codes/refresh tokens, and blocks plain PKCE by default',
      () async {
        Passport.routes(app.router, service: app.passport);

        // 1. Unauthenticated access to /oauth/clients is rejected (401)
        final unauthList = await tester.get('/oauth/clients');
        unauthList.assertUnauthorized();
        final unauthCreate = await tester.postJson('/oauth/clients', {
          'name': 'Rogue App',
          'redirect': 'https://evil.example/cb',
        });
        unauthCreate.assertUnauthorized();

        final user = User.query().create({
          'name': 'Ada',
          'email': 'ada@security.test',
          'password': app.hash.make('secret123'),
        });
        final uid = (user.id as num).toInt();

        // 2. Non-hardcoded signing secret
        expect(Passport.signingSecret, isNot('laravel-passport-secret'));
        expect(Passport.signingSecret.length, greaterThanOrEqualTo(32));

        final client = await app.passport.createClient(
          userId: uid,
          name: 'First Party',
          redirect: 'https://app.example/callback',
        );

        // 3. Disallow plain PKCE challenge by default on token exchange
        Passport.allowPlainPkce = false;
        final plainCode = await app.passport.createAuthorizationCode(
          clientId: client.id,
          userId: uid,
          codeChallenge: 'plaintext_verifier_value',
          codeChallengeMethod: 'plain',
        );
        await expectLater(
          app.passport.issueToken({
            'grant_type': 'authorization_code',
            'client_id': client.id,
            'client_secret': client.secret,
            'code': plainCode,
            'redirect_uri': 'https://app.example/callback',
            'code_verifier': 'plaintext_verifier_value',
          }),
          throwsA(isA<HttpException>()),
        );

        // 4. Reject mismatched redirect_uri on /oauth/authorize
        final mismatchAuth = await tester.actingAs(user).get(
              '/oauth/authorize?client_id=${client.id}&redirect_uri=${Uri.encodeComponent('https://attacker.example/steal')}',
            );
        mismatchAuth.assertStatus(400);

        // 5. Reject mismatched redirect_uri on token exchange
        final code = await app.passport.createAuthorizationCode(
          clientId: client.id,
          userId: uid,
        );
        await expectLater(
          app.passport.issueToken({
            'grant_type': 'authorization_code',
            'client_id': client.id,
            'client_secret': client.secret,
            'code': code,
            'redirect_uri': 'https://attacker.example/steal',
          }),
          throwsA(isA<HttpException>()),
        );

        // 6. Reject expired authorization code
        final expiredCode = Str.random(40);
        app.db.connection().insert(
          'INSERT INTO oauth_auth_codes (id, user_id, client_id, scopes, revoked, expires_at) VALUES (?, ?, ?, ?, 0, ?)',
          [
            expiredCode,
            uid,
            client.id,
            '[]',
            DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String(),
          ],
        );
        await expectLater(
          app.passport.issueToken({
            'grant_type': 'authorization_code',
            'client_id': client.id,
            'client_secret': client.secret,
            'code': expiredCode,
            'redirect_uri': 'https://app.example/callback',
          }),
          throwsA(isA<HttpException>()),
        );

        // 7. Reject expired refresh token
        final tokenRowId = Str.random(40);
        app.db.connection().insert(
          'INSERT INTO oauth_access_tokens (id, user_id, client_id, name, scopes, revoked, expires_at) VALUES (?, ?, ?, ?, ?, 0, ?)',
          [
            tokenRowId,
            uid,
            client.id,
            't',
            '[]',
            DateTime.now().add(const Duration(days: 1)).toIso8601String(),
          ],
        );
        final expiredRefresh = Str.random(40);
        app.db.connection().insert(
          'INSERT INTO oauth_refresh_tokens (id, access_token_id, revoked, expires_at) VALUES (?, ?, 0, ?)',
          [
            expiredRefresh,
            tokenRowId,
            DateTime.now().subtract(const Duration(minutes: 1)).toIso8601String(),
          ],
        );
        await expectLater(
          app.passport.issueToken({
            'grant_type': 'refresh_token',
            'client_id': client.id,
            'client_secret': client.secret,
            'refresh_token': expiredRefresh,
          }),
          throwsA(isA<HttpException>()),
        );
      },
    );

    test('Filesystem, ViewFinder, and Session prevent path traversal', () {
      final storageRoot = Directory('${tempDir.path}/disk_root')..createSync();
      final disk = LocalFilesystemDisk(storageRoot.path, Filesystem());
      expect(() => disk.path('../escape.txt'), throwsA(isA<ArgumentError>()));
      expect(() => disk.put('../../evil.txt', 'x'), throwsA(isA<ArgumentError>()));
      expect(() => disk.path('/../../etc/passwd'), throwsA(isA<ArgumentError>()));
      expect(
        p.isWithin(p.canonicalize(storageRoot.path), disk.path('/etc/passwd')),
        isTrue,
      );

      final viewsDir = Directory('${tempDir.path}/views')..createSync();
      File('${viewsDir.path}/home.blade.html').writeAsStringSync('hi');
      final finder = ViewFinder([viewsDir.path]);
      expect(finder.find('home'), endsWith('home.blade.html'));
      expect(() => finder.find('../../secrets'), throwsA(isA<ArgumentError>()));
      expect(() => finder.find('/etc/passwd'), throwsA(isA<ArgumentError>()));

      final sessDir = Directory('${tempDir.path}/sessions')..createSync();
      final fileHandler = FileSessionHandler(sessDir.path);
      File('${tempDir.path}/escape').writeAsStringSync('secret-outside');
      expect(fileHandler.read('../escape'), equals(''));
      expect(() => fileHandler.write('../../pwn', 'a'), throwsA(isA<ArgumentError>()));

      final store = SessionStore('s', fileHandler, '../../bad');
      expect(store.getId(), matches(RegExp(r'^[A-Za-z0-9]{40}$')));
      store.setId('../other');
      expect(store.getId(), matches(RegExp(r'^[A-Za-z0-9]{40}$')));
    });

    test('QueryBuilder, SchemaGrammar, and MongoQueryBuilder block injection vectors', () {
      // Operator injection blocked
      expect(
        () => app.db.table('users').where('id', '= 1 OR 1=1 --', 1),
        throwsArgumentError,
      );
      expect(
        () => app.db.table('users').orWhere('email', 'IS NOT', 'a'),
        throwsArgumentError,
      );

      // QueryGrammar.wrap quotes identifiers containing spaces or parens instead of passing raw
      const grammar = SQLiteGrammar();
      expect(grammar.wrap('name) FROM sqlite_master --'), '"name) FROM sqlite_master --"');
      expect(grammar.wrap(DB.raw('COUNT(*) AS aggregate')), 'COUNT(*) AS aggregate');

      // SchemaGrammar escapes single quotes in string defaults
      const schemaGrammar = PostgresSchemaGrammar();
      final sql = schemaGrammar.compileCreate(
        'items',
        const [ColumnSpec(name: 'note', kind: 'string', defaultValue: "o'hai")],
        const [],
      );
      expect(sql, contains("DEFAULT 'o''hai'"));

      // MongoQueryBuilder escapes regex metacharacters in LIKE patterns
      final mq = (app.db.connection('mongodb').table('users') as MongoQueryBuilder)
          .where('name', 'like', 'a.b+c(d)[e]*_');
      final filter = mq.toMongoQuery().filter;
      final rx = RegExp(filter['name'][r'$regex'] as String);
      expect(rx.hasMatch('a.b+c(d)[e]x'), isFalse);
      expect(rx.hasMatch('a.b+c(d)[e]*Z'), isTrue);
    });

    test('Telescope denies unauthenticated requests in production and redacts sensitive headers/fields', () async {
      Env.set('APP_ENV', 'production');
      final prodDir = Directory.systemTemp.createTempSync('laravel_prod_');
      final prodApp = createApplication(prodDir.path);
      try {
        TelescopeManager.routes(prodApp.router, prodApp.telescope);
        final prodTester = LaravelTestCase(prodApp);

        final res = await prodTester.get('/telescope/api/requests');
        res.assertForbidden();

        // Sensitive fields/headers redacted
        await prodApp.telescope.recordRequest(
          Request(
            method: 'POST',
            uri: Uri.parse('http://localhost/login'),
            headers: {
              'authorization': 'Bearer super-secret',
              'cookie': 'laravel_session=abc',
              'x-custom': 'visible',
            },
            body: {
              'email': 'ada@example.com',
              'password': 'my-password',
              'api_token': 'secret-token',
            },
          ),
          Response('ok', 200),
          5,
        );

        final entries =
            await prodApp.telescope.repository.get(type: TelescopeEntryType.request);
        expect(entries, hasLength(1));
        final content = entries.first['content'] as Map<String, dynamic>;
        expect(content['headers']['authorization'], equals('********'));
        expect(content['headers']['cookie'], equals('********'));
        expect(content['headers']['x-custom'], equals('visible'));
        expect(content['payload']['password'], equals('********'));
        expect(content['payload']['api_token'], equals('********'));
        expect(content['payload']['email'], equals('ada@example.com'));
      } finally {
        prodApp.terminate();
        prodDir.deleteSync(recursive: true);
      }
    });

    test('Cashier Stripe and Paddle webhooks fail closed when webhookSecret is missing', () async {
      final stripeCtrl =
          StripeWebhookController(app.db.connection(), webhookSecret: '');
      app.router.post('/wh/stripe', stripeCtrl.handle);
      final stripeRes = await tester.postJson('/wh/stripe', {'type': 'invoice.paid'});
      stripeRes.assertStatus(500);

      final paddleCtrl =
          PaddleWebhookController(app.db.connection(), webhookSecret: '');
      app.router.post('/wh/paddle', paddleCtrl.handle);
      final paddleRes =
          await tester.postJson('/wh/paddle', {'event_type': 'subscription.created'});
      paddleRes.assertStatus(500);
    });

    test('EncryptCookies drops tampered cookies, VerifyCsrfToken fails closed, RedirectResponse prevents CRLF & XSS', () async {
      // Tampered cookie removed by EncryptCookies
      final enc = app.encrypter!;
      final mw = EncryptCookies(enc);
      final req = Request(
        method: 'GET',
        uri: Uri.parse('http://localhost/'),
        cookies: {'prefs': 'tampered-not-valid-cipher'},
      );
      await mw.handle(req, (r) {
        expect((r as Request).cookies.containsKey('prefs'), isFalse);
        return Response('ok');
      });

      // StartSession sets HttpOnly, SameSite, and optional Secure flag
      final sessionResp = await StartSession(app.session, secure: true).handle(
        Request(method: 'GET', uri: Uri.parse('http://localhost/')),
        (_) => Response('ok'),
      );
      final cookie = (sessionResp as Response).cookies.single;
      expect(cookie.httpOnly, isTrue);
      expect(cookie.secure, isTrue);
      expect(cookie.sameSite, equals('lax'));

      // VerifyCsrfToken rejects POST without SessionStore
      final csrf = VerifyCsrfToken();
      await expectLater(
        () => csrf.handle(
          Request(method: 'POST', uri: Uri.parse('http://localhost/submit')),
          (_) => Response('ok'),
        ),
        throwsA(isA<HttpException>().having((e) => e.statusCode, 'statusCode', 419)),
      );

      // Response CRLF stripping & RedirectResponse HTML attribute escaping
      final unsafe =
          RedirectResponse('https://example.com/" onclick="alert(1)\r\nX-Evil: 1');
      expect(unsafe.headers['location'], isNot(contains('\r')));
      expect(unsafe.headers['location'], isNot(contains('\n')));
      expect(unsafe.body, isNot(contains('" onclick="alert(1)')));
      expect(unsafe.body, contains('&quot;'));
    });

    test('TrustProxies, TokenGuard query/hashing, SecurityHeadersMiddleware, ThrottleRequests, and production debug defaults', () async {
      // Request.fromShelf ignores X-Forwarded-For unless trustProxies is true
      final untrustedReq = await Request.fromShelf(
        shelf.Request(
          'GET',
          Uri.parse('http://localhost/ip'),
          headers: {'x-forwarded-for': '203.0.113.99'},
        ),
      );
      expect(untrustedReq.ip, equals('127.0.0.1'));
      final trustedReq = await Request.fromShelf(
        shelf.Request(
          'GET',
          Uri.parse('http://localhost/ip'),
          headers: {'x-forwarded-for': '203.0.113.99'},
        ),
        trustProxies: true,
      );
      expect(trustedReq.ip, equals('203.0.113.99'));

      // TokenGuard rejects query tokens unless allowQueryToken is true and supports SHA-256 hashed tokens
      final plainTok = 'tok_secret_value';
      final hashedTok = sha256.convert(utf8.encode(plainTok)).toString();
      final tokUser = User.query().create({
        'name': 'Token User',
        'email': 'tok@example.com',
        'password': app.hash.make('pw'),
      });
      app.db
          .table('users')
          .where('id', tokUser.id)
          .update({'remember_token': hashedTok});
      final provider = DatabaseUserProvider(app.db.connection(), app.hash);

      final queryOnlyReq = Request(
        method: 'GET',
        uri: Uri.parse('http://localhost/api?api_token=$plainTok'),
        query: {'api_token': plainTok},
      );
      final strictGuard = TokenGuard(
        provider,
        queryOnlyReq,
        storageKey: 'remember_token',
        hashTokens: true,
      );
      expect(await strictGuard.user(), isNull);

      final bearerReq = Request(
        method: 'GET',
        uri: Uri.parse('http://localhost/api'),
        headers: {'authorization': 'Bearer $plainTok'},
      );
      final hashedBearerGuard = TokenGuard(
        provider,
        bearerReq,
        storageKey: 'remember_token',
        hashTokens: true,
      );
      expect((await hashedBearerGuard.user())?.getAuthIdentifier(), isNotNull);

      // SecurityHeadersMiddleware & ThrottleRequests
      app.router.middleware([
        SecurityHeadersMiddleware(),
        ThrottleRequests(maxAttempts: 2, decayDuration: const Duration(minutes: 1)),
      ]).group(() {
        app.router.get('/limited', (_) => JsonResponse({'ok': true}));
      });

      final r1 = await tester.get('/limited');
      r1.assertOk();
      r1.assertHeader('x-content-type-options', 'nosniff');
      r1.assertHeader('x-frame-options', 'SAMEORIGIN');
      r1.assertHeader('referrer-policy', 'strict-origin-when-cross-origin');

      final r2 = await tester.get('/limited');
      r2.assertOk();
      final r3 = await tester.get('/limited');
      r3.assertStatus(429);

      // Production APP_DEBUG default & ephemeral Reverb secret
      Env.clear();
      Env.set('APP_ENV', 'production');
      final prodDir = Directory.systemTemp.createTempSync('laravel_prod_cfg_');
      final prodApp = createApplication(prodDir.path);
      try {
        expect(prodApp.isDebug, isFalse);
        expect(prodApp.reverbApp.secret, isNot('laravel-secret'));
        expect(prodApp.reverbApp.secret.length, greaterThanOrEqualTo(32));
      } finally {
        prodApp.terminate();
        prodDir.deleteSync(recursive: true);
      }
    });
  });
}
