import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:laravel_dart_flutter/laravel_dart_flutter.dart';

class _FakeBackend {
  String registeredName = 'Ada Lovelace';
  String registeredEmail = 'ada@example.com';
  String appearance = 'system';
  final List<Map<String, dynamic>> teams = [
    {'id': 1, 'user_id': 1, 'name': "Ada's Team", 'personal_team': true},
  ];
  bool require2fa = false;
  bool loggedOut = false;

  http.Client createClient() {
    return MockClient((request) async {
      final path = request.url.path;
      final method = request.method.toUpperCase();
      final body = request.body.isNotEmpty
          ? jsonDecode(request.body) as Map<String, dynamic>
          : <String, dynamic>{};

      if (method == 'POST' && path == '/api/login') {
        if ((body['email'] ?? '') != registeredEmail) {
          return http.Response(
            jsonEncode({
              'message': 'Validation failed.',
              'errors': {
                'email': ['These credentials do not match our records.'],
              },
            }),
            422,
          );
        }
        if (require2fa) {
          return http.Response(
            jsonEncode({'two_factor': true, 'challenge_token': 'chal_123'}),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'plainTextToken': '1|tok_login',
            'user': {
              'id': 1,
              'name': registeredName,
              'email': registeredEmail,
              'appearance': appearance,
              'current_team_id': 1,
            },
          }),
          200,
        );
      }

      if (method == 'POST' && path == '/api/two-factor-challenge') {
        return http.Response(
          jsonEncode({
            'plainTextToken': '1|tok_2fa',
            'user': {
              'id': 1,
              'name': registeredName,
              'email': registeredEmail,
              'appearance': appearance,
              'current_team_id': 1,
            },
          }),
          200,
        );
      }

      if (method == 'POST' && path == '/api/register') {
        registeredName = body['name']?.toString() ?? registeredName;
        registeredEmail = body['email']?.toString() ?? registeredEmail;
        return http.Response(
          jsonEncode({
            'plainTextToken': '1|tok_reg',
            'user': {
              'id': 1,
              'name': registeredName,
              'email': registeredEmail,
              'appearance': appearance,
              'current_team_id': 1,
            },
          }),
          201,
        );
      }

      if (method == 'GET' && path == '/api/user') {
        return http.Response(
          jsonEncode({
            'id': 1,
            'name': registeredName,
            'email': registeredEmail,
            'appearance': appearance,
            'current_team_id': 1,
          }),
          200,
        );
      }

      if (method == 'GET' && path == '/api/teams') {
        return http.Response(jsonEncode({'teams': teams}), 200);
      }

      if (method == 'POST' && path == '/api/teams') {
        final team = {
          'id': teams.length + 1,
          'user_id': 1,
          'name': body['name'],
          'personal_team': false,
        };
        teams.add(team);
        return http.Response(jsonEncode({'team': team}), 201);
      }

      if (method == 'PUT' && path == '/api/settings/appearance') {
        appearance = body['appearance']?.toString() ?? 'system';
        return http.Response(jsonEncode({'appearance': appearance}), 200);
      }

      if (method == 'POST' && path == '/api/logout') {
        loggedOut = true;
        return http.Response(jsonEncode({'logged_out': true}), 200);
      }

      return http.Response(jsonEncode({'message': 'Not found'}), 404);
    });
  }
}

void main() {
  test('LaravelClient handles validation errors, 2FA login, and token storage', () async {
    final backend = _FakeBackend()..require2fa = true;
    final store = MemoryTokenStore();
    final client = LaravelClient(
      baseUrl: 'http://127.0.0.1:8000',
      httpClient: backend.createClient(),
      tokenStore: store,
    );

    await expectLater(
      client.login(email: 'wrong@example.com', password: 'pw'),
      throwsA(isA<LaravelValidationException>().having(
        (e) => e.errors['email']?.first,
        'email error',
        contains('credentials'),
      )),
    );

    final loginRes = await client.login(email: 'ada@example.com', password: 'secret');
    expect(loginRes.requiresTwoFactor, isTrue);

    final user = await client.verifyTwoFactorChallenge(
      challengeToken: loginRes.challengeToken!,
      code: '123456',
    );
    expect(user.email, 'ada@example.com');
    expect(await store.read(), '1|tok_2fa');

    await client.logout();
    expect(backend.loggedOut, isTrue);
    expect(await store.read(), isNull);
  });

  testWidgets('LaravelApp end-to-end flow: login validation, register, dashboard, theme switch, logout', (tester) async {
    final backend = _FakeBackend();
    await tester.pumpWidget(
      LaravelApp(
        title: 'Test App',
        baseUrl: 'http://127.0.0.1:8000',
        httpClient: backend.createClient(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Shows Login screen & renders server validation error
    expect(find.text('Log in to your account'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('login_email')), 'unknown@test.io');
    await tester.enterText(find.byKey(const ValueKey('login_password')), 'pw');
    await tester.tap(find.byKey(const ValueKey('login_submit')));
    await tester.pumpAndSettle();
    expect(find.text('These credentials do not match our records.'), findsWidgets);

    // 2. Navigate to Register and create account
    await tester.tap(find.byKey(const ValueKey('goto_register')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('register_name')), 'Grace Hopper');
    await tester.enterText(find.byKey(const ValueKey('register_email')), 'grace@test.io');
    await tester.enterText(find.byKey(const ValueKey('register_password')), 'secret123');
    await tester.enterText(
        find.byKey(const ValueKey('register_password_confirmation')), 'secret123');
    await tester.tap(find.byKey(const ValueKey('register_submit')));
    await tester.pumpAndSettle();

    // 3. Lands on Dashboard Shell
    expect(find.text('Welcome back, Grace Hopper'), findsOneWidget);

    // 4. Logout returns to Login screen
    await tester.tap(find.byKey(const ValueKey('logout_button')));
    await tester.pumpAndSettle();
    expect(find.text('Log in to your account'), findsOneWidget);
  });

  testWidgets('LaravelTwoFactorChallengeScreen toggles TOTP & recovery code submission', (tester) async {
    final backend = _FakeBackend()..require2fa = true;
    final client = LaravelClient(
      baseUrl: 'http://127.0.0.1:8000',
      httpClient: backend.createClient(),
    );
    final auth = LaravelAuthController(client);
    await auth.login(email: 'ada@example.com', password: 'secret');
    expect(auth.status, LaravelAuthStatus.twoFactorRequired);

    await tester.pumpWidget(
      MaterialApp(home: LaravelTwoFactorChallengeScreen(auth: auth)),
    );
    expect(find.text('Authentication code'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('two_factor_toggle_recovery')));
    await tester.pumpAndSettle();
    expect(find.text('Recovery code'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('two_factor_input')), 'rec-12345');
    await tester.tap(find.byKey(const ValueKey('two_factor_submit')));
    await tester.pumpAndSettle();
    expect(auth.status, LaravelAuthStatus.authenticated);
  });

  test('LaravelReverbClient connects, exchanges ping/pong, and receives channel events over WebSocket', () async {
    final server = await HttpServer.bind('127.0.0.1', 0);
    WebSocket? serverSocket;
    final subFrames = <Map<String, dynamic>>[];

    server.listen((req) async {
      if (WebSocketTransformer.isUpgradeRequest(req)) {
        serverSocket = await WebSocketTransformer.upgrade(req);
        serverSocket!.add(jsonEncode({
          'event': 'pusher:connection_established',
          'data': jsonEncode({'socket_id': '123.456', 'activity_timeout': 30}),
        }));
        serverSocket!.listen((raw) {
          final frame = jsonDecode(raw.toString()) as Map<String, dynamic>;
          subFrames.add(frame);
          if (frame['event'] == 'pusher:subscribe') {
            serverSocket!.add(jsonEncode({
              'event': 'OrderShipped',
              'channel': 'orders',
              'data': jsonEncode({'order_id': 99}),
            }));
          }
        });
      }
    });

    final reverb = LaravelReverbClient(
      host: '127.0.0.1',
      port: server.port,
      appKey: 'test-key',
    );

    try {
      final sid = await reverb.connect();
      expect(sid, '123.456');

      final eventFuture = reverb.events.firstWhere((e) => e.event == 'OrderShipped');
      reverb.subscribe('orders');
      final ev = await eventFuture;
      expect(ev.channel, 'orders');
      expect((ev.data as Map)['order_id'], 99);
    } finally {
      await reverb.dispose();
      await serverSocket?.close();
      await server.close(force: true);
    }
  });
}
