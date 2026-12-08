import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:laravel_dart/app/models/user.dart';
import 'package:laravel_dart/bootstrap/app.dart';
import 'package:laravel_dart/database/migrations/migration_registry.dart';
import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';

class _SearchableArticle extends Model with Searchable {
  _SearchableArticle([super.initialAttributes]);

  @override
  String get table => 'articles';

  @override
  List<String> get fillable => const ['title', 'body', 'category'];
}

void main() {
  late Directory tempDir;
  late Application app;
  late LaravelTestCase tester;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('laravel_ecosystem_test_');
    Env.clear();
    Env.set('APP_ENV', 'testing');
    Env.set('APP_KEY', Encrypter.generateAppKey());
    Env.set('DB_DATABASE', ':memory:');
    Env.set('STRIPE_SECRET', 'sk_test_123');
    Env.set('PADDLE_API_KEY', 'pdl_test_123');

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

  group('Laravel Passport OAuth2 Tests', () {
    test('issues personal access tokens, verifies JWTs, and enforces CheckScopes', () async {
      final user = User.query().create({
        'name': 'Ada Lovelace',
        'email': 'ada@example.com',
        'password': 'secret',
      });
      final uid = (user.id as num).toInt();

      Passport.tokensCan({'read-orders': 'Read orders', 'write-orders': 'Write orders'});
      final pat = await app.passport.createPersonalAccessToken(
        userId: uid,
        name: 'CLI Token',
        scopes: ['read-orders'],
      );

      expect(pat.token.can('read-orders'), isTrue);
      expect(pat.token.cant('write-orders'), isTrue);

      Passport.routes(app.router, service: app.passport);
      app.router
          .get('/api/orders', (req) => JsonResponse({'user': (req.user() as GenericUser)['email']}))
          .middleware(CheckScopes(app.passport, ['read-orders']));
      app.router
          .post('/api/orders', (req) => JsonResponse({'ok': true}))
          .middleware(CheckScopes(app.passport, ['write-orders']));

      // Valid scope -> 200
      (await tester.getJson('/api/orders',
              headers: {'Authorization': 'Bearer ${pat.accessToken}'}))
          .assertOk()
          .assertJson({'user': 'ada@example.com'});

      // Missing scope -> 403
      (await tester.postJson('/api/orders', const {},
              {'Authorization': 'Bearer ${pat.accessToken}'}))
          .assertForbidden();

      // Revocation -> 401
      await app.passport.revokeAccessToken(pat.token.id);
      (await tester.getJson('/api/orders',
              headers: {'Authorization': 'Bearer ${pat.accessToken}'}))
          .assertUnauthorized();
    });

    test('supports client_credentials, password, authorization_code + PKCE, and refresh_token grants', () async {
      User.query().create({
        'name': 'Alan Turing',
        'email': 'alan@example.com',
        'password': 'enigma-password',
      });

      final client = await app.passport.createClient(
        name: 'Web App',
        redirect: 'https://app.test/callback',
        password: true,
      );

      // Client Credentials grant
      final cc = await app.passport.issueToken({
        'grant_type': 'client_credentials',
        'client_id': client.id,
        'client_secret': client.secret,
        'scope': 'metrics',
      });
      expect(cc['token_type'], 'Bearer');
      expect((await app.passport.validateBearerToken(cc['access_token'] as String))?.token.scopes,
          ['metrics']);

      // Password grant + Refresh token
      final pw = await app.passport.issueToken({
        'grant_type': 'password',
        'client_id': client.id,
        'client_secret': client.secret,
        'username': 'alan@example.com',
        'password': 'enigma-password',
      });
      expect(pw['refresh_token'], isNotNull);

      final refreshed = await app.passport.issueToken({
        'grant_type': 'refresh_token',
        'client_id': client.id,
        'client_secret': client.secret,
        'refresh_token': pw['refresh_token'],
      });
      expect(refreshed['access_token'], isNot(pw['access_token']));

      // Authorization Code + PKCE S256
      const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      final challenge = base64Url
          .encode(sha256.convert(utf8.encode(verifier)).bytes)
          .replaceAll('=', '');
      final code = await app.passport.createAuthorizationCode(
        userId: 1,
        clientId: client.id,
        scopes: ['profile'],
        codeChallenge: challenge,
        codeChallengeMethod: 'S256',
      );
      final ac = await app.passport.issueToken({
        'grant_type': 'authorization_code',
        'client_id': client.id,
        'client_secret': client.secret,
        'code': code,
        'code_verifier': verifier,
      });
      expect(ac['access_token'], isNotNull);

      // Artisan passport:client
      final out = CommandOutput(writeToStdout: false);
      expect(await Artisan.call('passport:client --personal --name=Mobile', output: out), 0);
      expect(out.fetch(), contains('Client created successfully.'));
    });
  });

  group('Laravel Scout Search Tests', () {
    test('indexes, searches, filters, and paginates with Collection, Database, and Meilisearch engines', () async {
      await app.db.connection().schema.createAsync('articles', (table) {
        table.id();
        table.string('title');
        table.text('body');
        table.string('category');
        table.timestamps();
      });

      final a1 = _SearchableArticle()
        ..fill({'title': 'Laravel Dart Guide', 'body': 'Building APIs', 'category': 'dart'})
        ..save();
      final a2 = _SearchableArticle()
        ..fill({'title': 'PHP Tips', 'body': 'Legacy guide', 'category': 'php'})
        ..save();

      // Collection engine
      final colEngine = app.scout.engine('collection');
      await a1.searchable(colEngine);
      await a2.searchable(colEngine);

      final found = await Searchable.search(_SearchableArticle.new, 'Dart', colEngine)
          .where('category', 'dart')
          .get();
      expect(found.length, 1);
      expect(found.first.attributes['title'], 'Laravel Dart Guide');

      final paged = await Searchable.search(_SearchableArticle.new, '', colEngine)
          .orderBy('title', 'asc')
          .paginate(1, 1);
      expect(paged.total, 2);
      expect(paged.items.length, 1);

      // Database SQL engine
      final dbEngine = app.scout.engine('database');
      final dbFound =
          await Searchable.search(_SearchableArticle.new, 'Legacy', dbEngine).get();
      expect(dbFound.length, 1);
      expect(dbFound.first.attributes['title'], 'PHP Tips');

      // Meilisearch engine with Http::fake()
      final fakeHttp = HttpClientManager()
        ..fake({
          'http://meili.local/indexes/articles/search': HttpClientResponse(
            statusCode: 200,
            body: jsonEncode({
              'hits': [
                {'id': 1, 'title': 'Laravel Dart Guide', 'body': 'Building APIs', 'category': 'dart'}
              ],
              'estimatedTotalHits': 1,
            }),
          ),
        });
      final meili = MeilisearchEngine(host: 'http://meili.local', apiKey: 'key', http: fakeHttp);
      final meiliResults =
          await Searchable.search(_SearchableArticle.new, 'Dart', meili).get();
      expect(meiliResults.length, 1);
      expect(meiliResults.first.attributes['title'], 'Laravel Dart Guide');
    });
  });

  group('Laravel Socialite OAuth Client Tests', () {
    test('generates redirect URLs, verifies CSRF state, and normalizes GitHub & Google users', () async {
      final fakeHttp = HttpClientManager()
        ..fake({
          'https://github.com/login/oauth/access_token': HttpClientResponse(
            statusCode: 200,
            body: jsonEncode({'access_token': 'gh_tok_123', 'expires_in': 3600}),
          ),
          'https://api.github.com/user': HttpClientResponse(
            statusCode: 200,
            body: jsonEncode({
              'id': 77,
              'login': 'octocat',
              'name': 'The Octocat',
              'email': 'octo@github.com',
              'avatar_url': 'https://avatars.example/77.png',
            }),
          ),
          'https://www.googleapis.com/oauth2/v3/userinfo': HttpClientResponse(
            statusCode: 200,
            body: jsonEncode({
              'sub': 'google-99',
              'name': 'Grace Hopper',
              'email': 'grace@google.com',
              'picture': 'https://lh3.example/99.png',
            }),
          ),
        });

      app.socialite.registerDriver(
        'github',
        () => GitHubProvider(
          clientId: 'gh-id',
          clientSecret: 'gh-secret',
          redirectUrl: 'https://app.test/auth/github/callback',
          http: fakeHttp,
        ),
      );
      app.socialite.registerDriver(
        'google',
        () => GoogleProvider(
          clientId: 'goog-id',
          clientSecret: 'goog-secret',
          redirectUrl: 'https://app.test/auth/google/callback',
          http: fakeHttp,
        ),
      );

      final session = app.session.driver();
      await session.start();
      final req1 = Request.create('/auth/github')..session = session;
      final redir = app.socialite.driver('github').redirect(req1);
      expect(redir.statusCode, 302);
      expect(redir.targetUrl, contains('github.com/login/oauth/authorize'));
      final state = Uri.parse(redir.targetUrl).queryParameters['state']!;

      // Invalid state throws InvalidStateException
      final badCb = Request.create('/auth/github/callback?code=abc&state=wrong')
        ..session = session;
      expect(
        () => app.socialite.driver('github').user(badCb),
        throwsA(isA<InvalidStateException>()),
      );

      // Valid callback returns normalized SocialiteUser
      final goodCb = Request.create('/auth/github/callback?code=abc&state=$state')
        ..session = session;
      final ghUser = await app.socialite.driver('github').user(goodCb);
      expect(ghUser.id, '77');
      expect(ghUser.nickname, 'octocat');
      expect(ghUser.email, 'octo@github.com');
      expect(ghUser.token, 'gh_tok_123');

      final gUser =
          await app.socialite.driver('google').userFromToken('goog_tok_456');
      expect(gUser.id, 'google-99');
      expect(gUser.email, 'grace@google.com');
    });
  });

  group('Laravel Telescope Watchers & Dashboard Tests', () {
    test('records requests, queries, logs into database and serves Telescope API', () async {
      app.telescope.repository = DatabaseTelescopeRepository(app.db.connection());
      TelescopeManager.routes(app.router, app.telescope);
      app.router
          .get('/ping', (_) => JsonResponse({'pong': true}))
          .middleware(TelescopeMiddleware(app.telescope));

      (await tester.getJson('/ping')).assertOk();
      await app.telescope.recordQuery('SELECT * FROM users', const [], 1.25);
      await app.telescope.recordLog('info', 'Booted');

      final reqResp = (await tester.getJson('/telescope/api/requests')).assertOk();
      final entries = reqResp.json('entries') as List;
      expect(entries.length, 1);
      expect((entries.first['content'] as Map)['uri'], 'ping');

      final uuid = entries.first['uuid'] as String;
      (await tester.getJson('/telescope/api/entries/$uuid')).assertOk();

      final queryResp = (await tester.getJson('/telescope/api/queries')).assertOk();
      expect((queryResp.json('entries') as List).length, 1);

      // Artisan telescope:clear
      final out = CommandOutput(writeToStdout: false);
      expect(await Artisan.call('telescope:clear', output: out), 0);
      final afterClear = (await tester.getJson('/telescope/api/requests')).assertOk();
      expect((afterClear.json('entries') as List), isEmpty);
    });
  });

  group('Laravel Cashier (Stripe & Paddle) Tests', () {
    test('Stripe: creates subscriptions, swaps, cancels, resumes, charges, and handles signed webhooks', () async {
      app.httpClient.fake({
        'https://api.stripe.com/v1/customers': HttpClientResponse(
          statusCode: 200,
          body: jsonEncode({'id': 'cus_test_1'}),
        ),
        'https://api.stripe.com/v1/subscriptions*': HttpClientResponse(
          statusCode: 200,
          body: jsonEncode({'id': 'sub_test_1', 'status': 'trialing', 'product': 'prod_pro'}),
        ),
        'https://api.stripe.com/v1/payment_intents': HttpClientResponse(
          statusCode: 200,
          body: jsonEncode({'id': 'pi_test_1', 'status': 'succeeded', 'amount': 2500}),
        ),
      });

      final sub = await app.stripe
          .newSubscription(
            userId: 1,
            email: 'ada@example.com',
            name: 'Ada',
            price: 'price_basic',
          )
          .trialDays(14)
          .quantity(2)
          .create();

      expect(sub.stripeId, 'sub_test_1');
      expect(sub.onTrial(), isTrue);
      expect(await app.stripe.subscribed(1, price: 'price_basic'), isTrue);

      final swapped = await app.stripe.swap(1, 'price_pro');
      expect(swapped.stripePrice, 'price_pro');

      final cancelled = await app.stripe.cancel(1);
      expect(cancelled.onGracePeriod(), isTrue);

      final resumed = await app.stripe.resume(1);
      expect(resumed.canceled(), isFalse);

      final charge = await app.stripe.charge(userId: 1, email: 'ada@example.com', amount: 2500);
      expect(charge['status'], 'succeeded');

      // Signed Stripe webhook
      const whSecret = 'whsec_test';
      final whPayload = jsonEncode({
        'type': 'customer.subscription.deleted',
        'data': {
          'object': {'id': 'sub_test_1', 'status': 'canceled'},
        },
      });
      final sig = StripeWebhookSignature.sign(whPayload, whSecret);
      final whController = StripeWebhookController(app.db.connection(), webhookSecret: whSecret);
      app.router.post('/stripe/webhook', whController.handle);

      (await tester.postJson(
        '/stripe/webhook',
        jsonDecode(whPayload) as Map<String, dynamic>,
        {'Stripe-Signature': sig},
      ))
          .assertOk();

      final afterWh = await app.stripe.subscription(1);
      expect(afterWh!.stripeStatus, 'canceled');
      expect(afterWh.ended(), isTrue);
    });

    test('Paddle: creates checkouts, syncs signed webhooks, pauses, resumes, and cancels', () async {
      app.httpClient.fake({
        'https://sandbox-api.paddle.com/customers': HttpClientResponse(
          statusCode: 200,
          body: jsonEncode({'data': {'id': 'ctm_paddle_1'}}),
        ),
        'https://sandbox-api.paddle.com/transactions': HttpClientResponse(
          statusCode: 200,
          body: jsonEncode({'data': {'id': 'txn_paddle_1', 'status': 'ready'}}),
        ),
        'https://sandbox-api.paddle.com/subscriptions/*': HttpClientResponse(
          statusCode: 200,
          body: jsonEncode({'data': {'id': 'sub_paddle_1'}}),
        ),
      });

      final checkout = await app.paddle.checkout(
        billableId: 5,
        email: 'grace@example.com',
        name: 'Grace Hopper',
        priceId: 'pri_pro_monthly',
      );
      expect((checkout['data'] as Map)['id'], 'txn_paddle_1');

      // Sync subscription.created webhook with HMAC signature
      const paddleSecret = 'pdl_ntfset_secret';
      final createdPayload = jsonEncode({
        'event_type': 'subscription.created',
        'data': {
          'id': 'sub_paddle_1',
          'customer_id': 'ctm_paddle_1',
          'status': 'active',
        },
      });
      final sig = PaddleWebhookSignature.sign(createdPayload, paddleSecret);
      final paddleWh = PaddleWebhookController(app.db.connection(), webhookSecret: paddleSecret);
      app.router.post('/paddle/webhook', paddleWh.handle);

      (await tester.postJson(
        '/paddle/webhook',
        jsonDecode(createdPayload) as Map<String, dynamic>,
        {'Paddle-Signature': sig},
      ))
          .assertOk();

      expect(await app.paddle.subscribed(5), isTrue);

      final paused = await app.paddle.pause(5);
      expect(paused.paused(), isTrue);

      final resumed = await app.paddle.resume(5);
      expect(resumed.active(), isTrue);

      final canceled = await app.paddle.cancelNow(5);
      expect(canceled.cancelled(), isTrue);
    });
  });
}
