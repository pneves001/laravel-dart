import 'dart:convert';
import 'dart:io';

import 'package:laravel_dart/bootstrap/app.dart';
import 'package:laravel_dart/database/migrations/migration_registry.dart';
import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';

class _CounterComponent extends LivewireComponent {
  int count = 0;
  String ownerRole = 'admin';

  @override
  String get name => 'counter';

  @override
  Set<String> get lockedProperties => const {'ownerRole'};

  @override
  Map<String, dynamic> state() => {
        'count': count,
        'ownerRole': ownerRole,
      };

  @override
  void hydrate(Map<String, dynamic> state) {
    count = (state['count'] as num?)?.toInt() ?? 0;
    ownerRole = state['ownerRole']?.toString() ?? 'admin';
  }

  @override
  Map<String, LivewireAction> get actions => {
        'increment': (_) => count++,
        'validateEmail': (args) async {
          await validate({'ownerRole': 'required|min:10'});
        },
      };

  @override
  String render() =>
      '<button wire:click="increment">Count: $count ($ownerRole)</button>';
}

/// Stateful cookie + CSRF test browser helper matching real browser sessions.
class _TestBrowser {
  final Application app;
  final Map<String, String> cookies = {};
  String csrfToken = '';

  _TestBrowser(this.app);

  Future<TestResponse> request(
    String method,
    String uri, {
    Map<String, dynamic> data = const {},
    Map<String, String> headers = const {},
    bool json = true,
  }) async {
    final req = Request.create(
      uri,
      method: method,
      parameters: json ? const {} : data,
      cookies: cookies,
      headers: {
        if (json) 'Accept': 'application/json',
        if (json && method != 'GET') 'Content-Type': 'application/json',
        if (csrfToken.isNotEmpty) 'X-CSRF-TOKEN': csrfToken,
        ...headers,
      },
      content: (json && method != 'GET') ? jsonEncode(data) : '',
    );
    final resp = await app.handleRequest(req);
    for (final c in resp.cookies) {
      cookies[c.name] = c.value;
    }
    final metaMatch = RegExp(r'<meta name="csrf-token" content="([^"]*)"')
        .firstMatch(resp.body);
    if (metaMatch != null && metaMatch.group(1)!.isNotEmpty) {
      csrfToken = metaMatch.group(1)!;
    }
    return TestResponse(resp);
  }
}

void main() {
  late Directory tempDir;
  late Application app;
  late LaravelTestCase tester;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('laravel_ui_kits_test_');
    Env.clear();
    Env.set('APP_ENV', 'testing');
    Env.set('APP_KEY', Encrypter.generateAppKey());
    Env.set('DB_DATABASE', ':memory:');
    Env.set('PBKDF2_ROUNDS', '1000');

    Inertia.flushShared();
    Inertia.version(null);

    app = createApplication(tempDir.path);
    tester = LaravelTestCase(app);
    await tester.refreshDatabase([
      ...appMigrations(),
      CreateUiKitTablesMigration(),
    ]);
  });

  tearDown(() {
    app.terminate();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Inertia.js v2 & React/Vue/Svelte Starter Kit Protocol Tests', () {
    test('renders initial HTML root shell, handles X-Inertia JSON visits, partial reloads, lazy/deferred props, and version conflicts', () async {
      Inertia.version('v1.2.3');
      var lazyHits = 0;

      UiKitRoutes.register(app, kit: UiKitKind.starterReact);
      app.router.middleware([
        'web',
        HandleInertiaRequests(appName: 'Acme App'),
      ]).group(() {
        app.router.get('/items', (Request req) {
          return Inertia.render(req, 'Items/Index', {
            'title': 'Items',
            'secretQuote': Inertia.always('Stay curious'),
            'heavyList': Inertia.lazy(() {
              lazyHits++;
              return ['a', 'b', 'c'];
            }),
            'metrics': Inertia.defer(() => {'total': 42}, 'analytics'),
          });
        });
      });

      // 1. Initial non-XHR browser visit renders HTML <div id="app" data-page="...">
      final htmlRes = await tester.get('/items');
      htmlRes.assertOk().assertSee('id="app"').assertSee('data-page=');
      expect(lazyHits, 0);

      // 2. XHR Inertia visit returns JSON with deferredProps metadata, omitting LazyProp
      final xhrRes = await tester.get('/items', headers: {
        'X-Inertia': 'true',
        'X-Inertia-Version': 'v1.2.3',
      });
      xhrRes
          .assertOk()
          .assertHeader('x-inertia', 'true')
          .assertJsonPath('component', 'Items/Index')
          .assertJsonPath('version', 'v1.2.3');
      final props = xhrRes.json('props') as Map<String, dynamic>;
      expect(props['title'], 'Items');
      expect(props.containsKey('heavyList'), isFalse);
      expect((xhrRes.json('deferredProps') as Map)['analytics'], ['metrics']);

      // 3. Partial reload evaluates requested LazyProp + includes AlwaysProp
      final partialRes = await tester.get('/items', headers: {
        'X-Inertia': 'true',
        'X-Inertia-Version': 'v1.2.3',
        'X-Inertia-Partial-Component': 'Items/Index',
        'X-Inertia-Partial-Data': 'heavyList',
      });
      partialRes.assertOk();
      final partialProps = partialRes.json('props') as Map<String, dynamic>;
      expect(partialProps['heavyList'], ['a', 'b', 'c']);
      expect(partialProps['secretQuote'], 'Stay curious');
      expect(partialProps.containsKey('title'), isFalse);
      expect(lazyHits, 1);

      // 4. Version mismatch returns 409 Conflict with X-Inertia-Location
      final mismatchRes = await tester.get('/items', headers: {
        'X-Inertia': 'true',
        'X-Inertia-Version': 'stale-version',
      });
      mismatchRes.assertStatus(409);
      expect(mismatchRes.baseResponse.headers['x-inertia-location'], contains('/items'));
    });
  });

  group('Livewire Runtime & Flux UI Component Tests', () {
    test('mounts signed component, runs /livewire/update actions, enforces locked props, and rejects tampered checksums', () async {
      final lw = LivewireManager(signingSecret: 'livewire-test-secret')
        ..register('counter', _CounterComponent.new);
      LivewireManager.routes(app.router, lw);

      final mountedHtml = await lw.mount('counter');
      expect(mountedHtml, contains('wire:id='));
      expect(mountedHtml, contains('wire:snapshot='));
      expect(mountedHtml, contains('Count: 0 (admin)'));

      final snapAttrMatch =
          RegExp(r'wire:snapshot="([^"]+)"').firstMatch(mountedHtml)!;
      final snapRaw = snapAttrMatch
          .group(1)!
          .replaceAll('&quot;', '"')
          .replaceAll('&amp;', '&');

      // Invoke allowed increment action
      final updateRes = await tester.postJson('/livewire/update', {
        'components': [
          {
            'snapshot': snapRaw,
            'updates': {'count': 5},
            'calls': [
              {'method': 'increment', 'params': []},
            ],
          }
        ],
      });
      updateRes.assertOk();
      final compOut = (updateRes.json('components') as List).first as Map<String, dynamic>;
      expect(compOut['effects']['html'], contains('Count: 6 (admin)'));

      // Tampering with snapshot checksum returns 403
      final tampered = Map<String, dynamic>.from(jsonDecode(snapRaw) as Map);
      tampered['checksum'] = 'deadbeef';
      final tamperedRes = await tester.postJson('/livewire/update', {
        'components': [
          {'snapshot': tampered, 'updates': {}, 'calls': []}
        ],
      });
      tamperedRes.assertForbidden();

      // Mutating locked property returns 403
      final lockedRes = await tester.postJson('/livewire/update', {
        'components': [
          {
            'snapshot': snapRaw,
            'updates': {'ownerRole': 'superadmin'},
            'calls': [],
          }
        ],
      });
      lockedRes.assertForbidden();

      // Invoking disallowed action returns 403
      final badActionRes = await tester.postJson('/livewire/update', {
        'components': [
          {
            'snapshot': snapRaw,
            'updates': {},
            'calls': [
              {'method': 'deleteAllUsers', 'params': []},
            ],
          }
        ],
      });
      badActionRes.assertForbidden();

      // Client JS endpoint & FluxUi escaping
      final jsRes = await tester.get('/livewire/livewire.js');
      jsRes.assertOk().assertSee('/livewire/update');

      final fluxHtml = FluxUi.card(
        '${FluxUi.button('<script>alert(1)</script>', wireClick: 'save')}${FluxUi.badge('Beta', color: 'green')}',
        title: '<b>Settings</b>',
      );
      expect(fluxHtml, isNot(contains('<script>alert(1)</script>')));
      expect(fluxHtml, contains('&lt;script&gt;'));
      expect(fluxHtml, contains('&lt;b&gt;Settings&lt;/b&gt;'));
    });
  });

  group('Starter Kit Auth, Two-Factor TOTP, Settings, API Tokens & Teams End-to-End Tests', () {
    test('handles registration, 2FA setup/confirm/challenge/recovery, profile/password/appearance settings, teams, and API tokens', () async {
      final runtime = UiKitRoutes.register(
        app,
        kit: UiKitKind.starterLivewire,
        enableTeams: true,
        enableTwoFactor: true,
        enableApiTokens: true,
      );

      final browser = _TestBrowser(app);

      // 1. Prime CSRF & session cookie on GET /register
      final regPage = await browser.request('GET', '/register', json: false);
      regPage.assertOk();
      expect(browser.csrfToken, isNotEmpty);

      // 2. Register user via stateful web route
      final regRes = await browser.request('POST', '/register', data: {
        'name': 'Ada Lovelace',
        'email': 'ada@starter.test',
        'password': 'password123',
        'password_confirmation': 'password123',
      });
      regRes.assertCreated();

      // Personal team should have been created automatically
      final teamsList = await browser.request('GET', '/teams');
      teamsList.assertOk();
      final teamRows = teamsList.json('teams') as List;
      expect(teamRows, hasLength(1));
      expect(teamRows.first['name'], "Ada's Team");

      // 3. Appearance update validates allowlist & persists
      final badTheme = await browser.request('PUT', '/settings/appearance', data: {
        'appearance': 'neon-rainbow',
      });
      badTheme.assertUnprocessable();

      final goodTheme = await browser.request('PUT', '/settings/appearance', data: {
        'appearance': 'dark',
      });
      goodTheme.assertOk().assertJsonPath('appearance', 'dark');

      // 4. Enable & confirm TOTP Two-Factor Authentication
      final enable2fa =
          await browser.request('POST', '/user/two-factor-authentication');
      enable2fa.assertOk();
      final totpSecret = enable2fa.json('secret') as String;
      final recoveryCodes =
          (enable2fa.json('recovery_codes') as List).cast<String>();
      expect(enable2fa.json('qr_svg').toString(), contains('<svg'));
      expect(recoveryCodes, hasLength(8));

      final badConfirm = await browser.request(
        'POST',
        '/user/confirmed-two-factor-authentication',
        data: {'code': '000000'},
      );
      badConfirm.assertUnprocessable();

      final validCode = TotpAuthenticator.codeAt(totpSecret);
      final okConfirm = await browser.request(
        'POST',
        '/user/confirmed-two-factor-authentication',
        data: {'code': validCode},
      );
      okConfirm.assertOk().assertJsonPath('confirmed', true);

      // 5. Logout then login triggers two-factor challenge & consumes recovery code
      await browser.request('POST', '/logout');
      await browser.request('GET', '/login', json: false);
      final loginChallenge = await browser.request('POST', '/login', data: {
        'email': 'ada@starter.test',
        'password': 'password123',
      });
      loginChallenge.assertOk().assertJsonPath('two_factor', true);

      final dashBlocked = await browser.request('GET', '/dashboard');
      dashBlocked.assertUnauthorized();

      final finishChallenge =
          await browser.request('POST', '/two-factor-challenge', data: {
        'recovery_code': recoveryCodes.first,
      });
      finishChallenge.assertOk().assertJsonPath('redirect', '/dashboard');

      // Recovery code is single-use: second attempt fails
      await browser.request('POST', '/logout');
      await browser.request('GET', '/login', json: false);
      await browser.request('POST', '/login', data: {
        'email': 'ada@starter.test',
        'password': 'password123',
      });
      final reusedCode =
          await browser.request('POST', '/two-factor-challenge', data: {
        'recovery_code': recoveryCodes.first,
      });
      reusedCode.assertUnprocessable();

      // Complete challenge with TOTP code
      final finishTotp =
          await browser.request('POST', '/two-factor-challenge', data: {
        'code': TotpAuthenticator.codeAt(totpSecret),
      });
      finishTotp.assertOk();

      // 6. Email verification signed link works
      final adaRow = await app.db
          .connection()
          .table('users')
          .where('email', 'ada@starter.test')
          .firstAsync();
      final adaId = (adaRow!['id'] as num).toInt();
      final verifyUrl = UiKitRoutes.signEmailVerificationUrl(
        app,
        userId: adaId,
        email: 'ada@starter.test',
      );
      final verified = await browser.request('GET', verifyUrl);
      verified.assertOk().assertJsonPath('verified', true);

      // 7. Create & verify Jetstream API token + Teams permissions
      final tokRes = await browser.request('POST', '/user/api-tokens', data: {
        'name': 'CI Deploy Key',
        'abilities': ['read', 'deploy'],
      });
      tokRes.assertCreated();
      final plainToken = tokRes.json('plainTextToken') as String;
      final tokenRecord = await runtime.tokens.findValidToken(plainToken);
      expect(tokenRecord, isNotNull);
      expect(runtime.tokens.tokenCan(tokenRecord!, 'deploy'), isTrue);
      expect(runtime.tokens.tokenCan(tokenRecord, 'delete'), isFalse);

      // Create non-personal team & update password
      final teamRes = await browser.request('POST', '/teams', data: {
        'name': 'Engineering',
      });
      teamRes.assertCreated();

      final pwUpdate = await browser.request('PUT', '/settings/password', data: {
        'current_password': 'password123',
        'password': 'new-password-456',
        'password_confirmation': 'new-password-456',
      });
      pwUpdate.assertOk();

      final userAfterPw = await app.db
          .connection()
          .table('users')
          .where('id', adaId)
          .firstAsync();
      expect(app.hash.check('new-password-456', userAfterPw!['password'] as String), isTrue);
    });

    test('Breeze API kit authenticates stateless requests with Sanctum-style Bearer tokens', () async {
      UiKitRoutes.register(app, kit: UiKitKind.breezeApi);

      final regRes = await tester.postJson('/api/register', {
        'name': 'API User',
        'email': 'api@example.com',
        'password': 'secret-password',
        'password_confirmation': 'secret-password',
        'device_name': 'cli',
      });
      regRes.assertCreated();
      final bearer = regRes.json('plainTextToken') as String;

      final meUnauth = await tester.getJson('/api/user');
      expect(meUnauth.statusCode, anyOf(401, 500));

      final meAuth = await tester.getJson('/api/user', headers: {
        'Authorization': 'Bearer $bearer',
      });
      meAuth.assertOk().assertJsonPath('email', 'api@example.com');
    });
  });

  group('UI Kit Scaffolder & Artisan Commands Tests', () {
    test('scaffolds all Laravel UI, Breeze, Jetstream, and Starter Kits cleanly via Artisan', () async {
      final workOs = WorkOsAuthKit(clientId: 'client_123', apiKey: 'sk_test');
      expect(
        workOs.authorizationUrl(
          redirectUri: 'http://localhost:8000/authenticate',
          state: 'st_abc',
        ),
        contains('api.workos.com/user_management/authorize'),
      );

      // 1. Starter React Kit
      var code = await app.handleCommand(['ui:install', 'starter:react', '--force']);
      expect(code, 0);
      expect(File('${tempDir.path}/resources/js/pages/Dashboard.tsx').existsSync(), isTrue);
      expect(File('${tempDir.path}/resources/js/pages/settings/TwoFactor.tsx').existsSync(), isTrue);
      expect(File('${tempDir.path}/resources/js/components/ui/button.tsx').existsSync(), isTrue);
      expect(File('${tempDir.path}/package.json').readAsStringSync(), contains('@inertiajs/react'));

      // 2. Starter Vue Kit
      code = await app.handleCommand(['ui:install', 'starter:vue', '--force']);
      expect(code, 0);
      expect(File('${tempDir.path}/resources/js/pages/Dashboard.vue').existsSync(), isTrue);
      expect(File('${tempDir.path}/package.json').readAsStringSync(), contains('reka-ui'));

      // 3. Starter Svelte Kit
      code = await app.handleCommand(['ui:install', 'starter:svelte', '--force']);
      expect(code, 0);
      expect(File('${tempDir.path}/resources/js/pages/Dashboard.svelte').existsSync(), isTrue);
      expect(File('${tempDir.path}/package.json').readAsStringSync(), contains('@inertiajs/svelte'));

      // 4. Breeze Blade & Livewire
      code = await app.handleCommand(['breeze:install', 'blade', '--force']);
      expect(code, 0);
      expect(File('${tempDir.path}/resources/views/auth/login.blade.html').existsSync(), isTrue);

      // Verify scaffolded Blade login view actually renders cleanly with CSRF field
      final renderedLogin = await app.view
          .make('auth.login', {'_token': 'tok_123'})
          .render();
      expect(renderedLogin, contains('value="tok_123"'));

      // 5. Jetstream Teams & API
      code = await app.handleCommand(
          ['jetstream:install', 'inertia', '--teams', '--api', '--force']);
      expect(code, 0);
      expect(File('${tempDir.path}/resources/js/pages/Teams/Show.vue').existsSync(), isTrue);
      expect(File('${tempDir.path}/resources/js/pages/API/Index.vue').existsSync(), isTrue);

      // 6. Laravel UI (bootstrap / vue / react)
      code = await app.handleCommand(['ui', 'bootstrap', '--auth', '--force']);
      expect(code, 0);
      expect(File('${tempDir.path}/resources/sass/app.scss').existsSync(), isTrue);
      expect(File('${tempDir.path}/resources/views/home.blade.html').existsSync(), isTrue);

      // 7. Flutter UI Kit Scaffolder (flutter:install & ui:install flutter)
      code = await app.handleCommand(['flutter:install', '--teams', '--force']);
      expect(code, 0);
      expect(File('${tempDir.path}/flutter_app/pubspec.yaml').existsSync(), isTrue);
      expect(
        File('${tempDir.path}/flutter_app/lib/main.dart').readAsStringSync(),
        contains('LaravelApp('),
      );
      expect(
        File('${tempDir.path}/flutter_app/lib/config/backend.dart').existsSync(),
        isTrue,
      );
    });

    test('Flutter API backend handles registration, 422 validation JSON, 2FA challenge_token, teams, settings, and logout', () async {
      UiKitRoutes.register(app, kit: UiKitKind.flutter);

      // 1. Validation returns structured 422 JSON {message, errors}
      final badReg = await tester.postJson('/api/register', {
        'name': 'Ada',
        'email': 'not-an-email',
        'password': 'short',
        'password_confirmation': 'mismatch',
      });
      badReg.assertStatus(422);
      expect(badReg.json('errors'), isA<Map<String, dynamic>>());

      // 2. Register issues Bearer token + personal team
      final reg = await tester.postJson('/api/register', {
        'name': 'Flutter Ada',
        'email': 'flutter@example.com',
        'password': 'password123',
        'password_confirmation': 'password123',
      });
      reg.assertCreated();
      final bearer = reg.json('plainTextToken') as String;
      final authHdr = {'Authorization': 'Bearer $bearer'};

      // 3. Profile, Appearance & Password settings
      final prof = await tester.call(
        'PATCH',
        '/api/settings/profile',
        content: jsonEncode({'name': 'Ada Updated', 'email': 'flutter@example.com'}),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          ...authHdr,
        },
      );
      prof.assertOk();

      final theme = await tester.putJson('/api/settings/appearance', {'appearance': 'dark'}, authHdr);
      theme.assertOk().assertJsonPath('appearance', 'dark');

      final me = await tester.getJson('/api/user', headers: authHdr);
      me.assertOk().assertJsonPath('name', 'Ada Updated').assertJsonPath('appearance', 'dark');

      // 4. Teams endpoint
      final createdTeam = await tester.postJson('/api/teams', {'name': 'Mobile Squad'}, authHdr);
      createdTeam.assertCreated();
      final teamsRes = await tester.getJson('/api/teams', headers: authHdr);
      teamsRes.assertOk();
      expect((teamsRes.json('teams') as List).length, 2);

      // 5. Stateless 2FA setup + confirm + login challenge_token flow
      final setup2fa = await tester.postJson('/api/user/two-factor-authentication', {}, authHdr);
      setup2fa.assertOk();
      final secret = setup2fa.json('secret') as String;
      expect(setup2fa.json('otpauth_url').toString(), startsWith('otpauth://totp/'));

      final confirm2fa = await tester.postJson(
        '/api/user/confirmed-two-factor-authentication',
        {'code': TotpAuthenticator.codeAt(secret)},
        authHdr,
      );
      confirm2fa.assertOk().assertJsonPath('confirmed', true);

      final login2fa = await tester.postJson('/api/login', {
        'email': 'flutter@example.com',
        'password': 'password123',
      });
      login2fa.assertOk().assertJsonPath('two_factor', true);
      final challengeToken = login2fa.json('challenge_token') as String;

      final done2fa = await tester.postJson('/api/two-factor-challenge', {
        'challenge_token': challengeToken,
        'code': TotpAuthenticator.codeAt(secret),
      });
      done2fa.assertOk();
      final secondBearer = done2fa.json('plainTextToken') as String;
      expect(secondBearer, isNotEmpty);

      // 6. Logout revokes Bearer token
      await tester.postJson('/api/logout', {}, {'Authorization': 'Bearer $secondBearer'});
      final revokedMe = await tester.getJson('/api/user', headers: {
        'Authorization': 'Bearer $secondBearer',
      });
      revokedMe.assertUnauthorized();
    });
  });
}
