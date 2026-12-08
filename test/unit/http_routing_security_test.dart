import 'dart:io';

import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';

void main() {
  group('HTTP Request, Response & Middleware Unit Tests', () {
    test('Request parses query, json body, bearer token, headers, and helpers', () {
      final req = Request.create(
        '/api/posts?page=2&active=true',
        method: 'POST',
        content: '{"title":"  Hello  ","empty":"","count":"7"}',
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer tok_abc',
        },
      );

      expect(req.path, 'api/posts');
      expect(req.isMethod('post'), isTrue);
      expect(req.expectsJson(), isTrue);
      expect(req.bearerToken(), 'tok_abc');
      expect(req.integer('page'), 2);
      expect(req.boolean('active'), isTrue);
      expect(req.only(['title']), {'title': '  Hello  '});
      expect(req.except(['empty']).containsKey('empty'), isFalse);
    });

    test('TrimStrings, ConvertEmptyStringsToNull, and HandleCors middlewares transform requests/responses', () async {
      final req = Request.create(
        '/submit',
        method: 'POST',
        parameters: {'name': '  Ada  ', 'bio': '', 'password': '  secret  '},
      );

      final resp = await Pipeline<Request>()
          .send(req)
          .through([
            TrimStrings(),
            ConvertEmptyStringsToNull(),
            HandleCors(allowOrigin: 'https://app.test'),
          ])
          .then((r) => JsonResponse(r.all()));

      expect(req.body['name'], 'Ada');
      expect(req.body['password'], '  secret  '); // excluded from trimming
      expect(req.body['bio'], isNull);
      expect(resp.headers['access-control-allow-origin'], 'https://app.test');

      final optionsResp = await HandleCors().handle(
        Request.create('/submit', method: 'OPTIONS'),
        (_) => Response('should not reach'),
      ) as Response;
      expect(optionsResp.statusCode, 204);
    });
  });

  group('Cookie & Encryption Middleware Unit Tests', () {
    test('CookieJar and EncryptCookies encrypt outgoing and decrypt incoming cookies', () async {
      final enc = Encrypter.fromAppKey(Encrypter.generateAppKey());
      final jar = CookieJar();
      final cookie = jar.make('theme', 'dark', minutes: 60);
      expect(cookie.toSetCookieHeader(), contains('theme=dark'));
      expect(cookie.toSetCookieHeader(), contains('Max-Age=3600'));
      expect(jar.forget('theme').toSetCookieHeader(), contains('Max-Age=0'));

      final middleware = EncryptCookies(enc, except: {'plain'});
      final outResp = await middleware.handle(
        Request.create('/', cookies: {'plain': 'ok'}),
        (_) => Response('ok')
          ..withCookie(const Cookie('session_val', 'secret-123'))
          ..withCookie(const Cookie('plain', 'visible')),
      ) as Response;

      final encryptedCookie =
          outResp.cookies.firstWhere((c) => c.name == 'session_val');
      expect(encryptedCookie.value, isNot('secret-123'));
      expect(
        outResp.cookies.firstWhere((c) => c.name == 'plain').value,
        'visible',
      );

      // Incoming encrypted cookie gets decrypted cleanly
      final inReq =
          Request.create('/', cookies: {'session_val': encryptedCookie.value});
      await middleware.handle(inReq, (r) {
        expect((r as Request).cookie('session_val'), 'secret-123');
        return Response('ok');
      });
    });
  });

  group('Routing & URL Generation Unit Tests', () {
    test('Router matches parameterized, constrained, prefixed, and named routes', () async {
      final router = Router(Dispatcher(), Container());
      router.prefix('api/v1').name('api.').group(() {
        router
            .get('/users/{id}/{tab?}', (req) {
              return JsonResponse({
                'id': req.routeParam('id'),
                'tab': req.routeParam('tab', 'profile'),
              });
            })
            .whereNumber('id')
            .name('users.show');
      });

      final url = UrlGenerator(router.routes, baseUrl: 'https://example.test');
      expect(
        url.route('api.users.show', {'id': 42, 'sort': 'asc'}),
        'https://example.test/api/v1/users/42?sort=asc',
      );

      final ok = await router.dispatch(Request.create('/api/v1/users/42'));
      expect(ok.statusCode, 200);
      expect(ok.body, contains('"id":"42"'));
      expect(ok.body, contains('"tab":"profile"'));

      expect(
        () => router.dispatch(Request.create('/api/v1/users/abc')),
        throwsA(isA<NotFoundHttpException>()),
      );
    });
  });

  group('Session & CSRF Unit Tests', () {
    test('SessionStore ages flash data and VerifyCsrfToken enforces _token', () async {
      final tmp = Directory.systemTemp.createTempSync('session_test_');
      try {
        final mgr = SessionManager(
          defaultDriver: 'file',
          handlers: {'file': FileSessionHandler(tmp.path)},
        );
        final store = mgr.driver();
        await store.start();
        store.put('user', 'ada');
        store.flash('status', 'Saved!');
        await store.save();

        // Reload in next request: flashed key available once, then aged out on save
        final nextStore = mgr.driver()..setId(store.getId());
        await nextStore.start();
        expect(nextStore.get('user'), 'ada');
        expect(nextStore.get('status'), 'Saved!');
        await nextStore.save();

        final thirdStore = mgr.driver()..setId(store.getId());
        await thirdStore.start();
        expect(thirdStore.has('status'), isFalse);

        // VerifyCsrfToken rejects mismatched POST and allows valid token
        final csrf = VerifyCsrfToken(except: {'webhooks/*'});
        final badPost = Request.create('/profile', method: 'POST')
          ..session = thirdStore;
        expect(
          () => csrf.handle(badPost, (_) => Response('ok')),
          throwsA(isA<HttpException>()),
        );

        final goodPost = Request.create(
          '/profile',
          method: 'POST',
          parameters: {'_token': thirdStore.token()},
        )..session = thirdStore;
        final res = await csrf.handle(goodPost, (_) => Response('ok')) as Response;
        expect(res.statusCode, 200);

        final webhookPost = Request.create('/webhooks/stripe', method: 'POST')
          ..session = thirdStore;
        final whRes =
            await csrf.handle(webhookPost, (_) => Response('ok')) as Response;
        expect(whRes.statusCode, 200);
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });
  });

  group('Translation, Blade & Validation Unit Tests', () {
    test('Translator handles replacements, fallback locale, and choice pluralization', () {
      final loader = ArrayLoader()
        ..addMessages('en', 'messages', {
          'welcome': 'Welcome, :name!',
          'apples': 'There is one apple|There are :count apples',
        })
        ..addMessages('es', 'messages', {
          'welcome': 'Bienvenido, :name!',
        });
      final translator = Translator(loader, 'es', fallback: 'en');
      expect(translator.get('messages.welcome', replace: {'name': 'Ada'}),
          'Bienvenido, Ada!');
      // Falls back to 'en'
      expect(translator.choice('messages.apples', 1), 'There is one apple');
      expect(translator.choice('messages.apples', 5), 'There are 5 apples');
    });

    test('BladeCompiler handles @extends/@section/@yield, @include, nested @if, @unless, @auth, @csrf', () {
      final tmp = Directory.systemTemp.createTempSync('blade_test_');
      try {
        File('${tmp.path}/layout.blade.html').writeAsStringSync(
            '<html><title>@yield(\'title\', \'Default\')</title><body>@yield(\'content\')</body></html>');
        File('${tmp.path}/partial.blade.html')
            .writeAsStringSync('<span>PARTIAL</span>');
        File('${tmp.path}/page.blade.html').writeAsStringSync(
          "@extends('layout')\n"
          "@section('title', 'Home')\n"
          "@section('content')\n"
          '{{-- hidden comment --}}\n'
          "@include('partial')\n"
          '@if(outer)@if(inner)<b>BOTH</b>@endif@endif\n'
          '@unless(blocked)<p>OPEN</p>@endunless\n'
          '@auth<span>IN</span>@else<span>OUT</span>@endauth\n'
          '@csrf\n'
          '@endsection',
        );

        final vf = ViewFactory(ViewFinder([tmp.path]));
        final html = vf.render('page', {
          'outer': true,
          'inner': true,
          'blocked': false,
          'auth': true,
          '_token': 'tok123',
        });

        expect(html, contains('<title>Home</title>'));
        expect(html, contains('<span>PARTIAL</span>'));
        expect(html, contains('<b>BOTH</b>'));
        expect(html, contains('<p>OPEN</p>'));
        expect(html, contains('<span>IN</span>'));
        expect(html, isNot(contains('hidden comment')));
        expect(html, contains('value="tok123"'));
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });

    test('Validator validates all built-in rules and DatabasePresenceVerifier unique/exists', () async {
      final conn = SqliteConnection.inMemory();
      try {
        conn.schema.create('users', (t) {
          t.id();
          t.string('email').unique();
        });
        conn.table('users').insert({'email': 'taken@example.com'});

        final factory = ValidationFactory(
          presenceVerifier: DatabasePresenceVerifier(conn),
        );

        final ok = await factory.make(
          {
            'url': 'https://example.com',
            'uuid': '550e8400-e29b-41d4-a716-446655440000',
            'role': 'admin',
            'password': 'secret',
            'password_confirmation': 'secret',
            'email': 'taken@example.com',
            'new_email': 'free@example.com',
            'dob': '2020-01-01',
            'note': null,
          },
          {
            'url': 'required|url',
            'uuid': 'required|uuid',
            'role': [Rule.inValues(['admin', 'user'])],
            'password': 'required|confirmed|min:6',
            'email': [Rule.exists('users', 'email')],
            'new_email': [Rule.unique('users', 'email')],
            'dob': 'date',
            'note': 'nullable|string',
          },
        ).validate();
        expect(ok['role'], 'admin');

        final dup = factory.make(
          {'email': 'taken@example.com'},
          {'email': 'unique:users,email'},
        );
        expect(await dup.fails(), isTrue);
        expect(dup.errors().first('email'), contains('already been taken'));
      } finally {
        conn.close();
      }
    });
  });
}
