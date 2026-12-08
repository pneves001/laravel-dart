import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:laravel_dart/bootstrap/app.dart';
import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  group('Laravel Reverb Unit & Signature Tests', () {
    test('signs and verifies private, presence, and REST API signatures', () {
      const reverbApp = ReverbApp(
        id: '100001',
        key: 'my-key',
        secret: 'my-secret',
      );

      final privAuth = reverbApp.signChannelAuth('123.456', 'private-orders.1');
      expect(reverbApp.verifyChannelAuth('123.456', 'private-orders.1', privAuth), isTrue);
      expect(reverbApp.verifyChannelAuth('123.456', 'private-orders.2', privAuth), isFalse);

      final channelData = jsonEncode({'user_id': '42', 'user_info': {'name': 'Ada'}});
      final presAuth =
          reverbApp.signChannelAuth('123.456', 'presence-chat', channelData);
      expect(
        reverbApp.verifyChannelAuth('123.456', 'presence-chat', presAuth, channelData),
        isTrue,
      );

      final body = '{"name":"OrderShipped","channels":["orders"]}';
      final signedQuery = reverbApp.signApiQuery('POST', '/apps/100001/events', body: body);
      expect(
        reverbApp.verifyApiRequest('POST', '/apps/100001/events', signedQuery, body: body),
        isTrue,
      );
      expect(
        reverbApp.verifyApiRequest('POST', '/apps/100001/events', signedQuery, body: '{}'),
        isFalse,
      );
    });
  });

  group('Laravel Reverb Live WebSocket & HTTP API Feature Tests', () {
    late Directory tempDir;
    late Application app;
    late ReverbServer server;
    late int port;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('laravel_reverb_test_');
      Env.clear();
      Env.set('APP_ENV', 'testing');
      Env.set('DB_DATABASE', ':memory:');
      Env.set('REVERB_APP_ID', '9001');
      Env.set('REVERB_APP_KEY', 'reverb-test-key');
      Env.set('REVERB_APP_SECRET', 'reverb-test-secret');

      app = createApplication(tempDir.path);
      server = app.reverbServer;
      final bound = await server.start(host: '127.0.0.1', port: 0);
      port = bound.port;
    });

    tearDown(() async {
      await server.stop(force: true);
      app.terminate();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    Future<({WebSocketChannel ws, StreamQueue<Map<String, dynamic>> queue, String socketId})>
        connectClient() async {
      final ws = WebSocketChannel.connect(
        Uri.parse('ws://127.0.0.1:$port/app/reverb-test-key'),
      );
      await ws.ready;
      final queue = StreamQueue<Map<String, dynamic>>(
        ws.stream.map((raw) => jsonDecode(raw as String) as Map<String, dynamic>),
      );
      final welcome = await queue.next;
      expect(welcome['event'], 'pusher:connection_established');
      final welcomeData = jsonDecode(welcome['data'] as String) as Map<String, dynamic>;
      return (ws: ws, queue: queue, socketId: welcomeData['socket_id'] as String);
    }

    test('handles ping/pong, public subscription, and ReverbBroadcaster delivery', () async {
      final client = await connectClient();
      try {
        // Ping / Pong
        client.ws.sink.add(jsonEncode({'event': 'pusher:ping'}));
        final pong = await client.queue.next;
        expect(pong['event'], 'pusher:pong');

        // Subscribe to public channel
        client.ws.sink.add(jsonEncode({
          'event': 'pusher:subscribe',
          'data': {'channel': 'announcements'},
        }));
        final subOk = await client.queue.next;
        expect(subOk['event'], 'pusher_internal:subscription_succeeded');
        expect(subOk['channel'], 'announcements');

        // Broadcast via Laravel BroadcastManager('reverb')
        await app.broadcast.connection('reverb').broadcast(
          [const Channel('announcements')],
          'NewRelease',
          {'version': '1.0.0'},
        );

        final msg = await client.queue.next;
        expect(msg['event'], 'NewRelease');
        expect(msg['channel'], 'announcements');
        final decodedData = jsonDecode(msg['data'] as String) as Map<String, dynamic>;
        expect(decodedData['version'], '1.0.0');
      } finally {
        await client.queue.cancel();
        await client.ws.sink.close();
      }
    });

    test('enforces private channel auth and relays client-* whispers', () async {
      final c1 = await connectClient();
      final c2 = await connectClient();
      try {
        // Reject invalid auth
        c1.ws.sink.add(jsonEncode({
          'event': 'pusher:subscribe',
          'data': {'channel': 'private-room.1', 'auth': 'bad:sig'},
        }));
        final errFrame = await c1.queue.next;
        expect(errFrame['event'], 'pusher:error');

        // Valid auth for c1 and c2
        final auth1 = app.reverbApp.signChannelAuth(c1.socketId, 'private-room.1');
        final auth2 = app.reverbApp.signChannelAuth(c2.socketId, 'private-room.1');

        c1.ws.sink.add(jsonEncode({
          'event': 'pusher:subscribe',
          'data': {'channel': 'private-room.1', 'auth': auth1},
        }));
        expect((await c1.queue.next)['event'], 'pusher_internal:subscription_succeeded');

        c2.ws.sink.add(jsonEncode({
          'event': 'pusher:subscribe',
          'data': {'channel': 'private-room.1', 'auth': auth2},
        }));
        expect((await c2.queue.next)['event'], 'pusher_internal:subscription_succeeded');

        // c1 sends client-typing whisper -> c2 receives, c1 does not
        c1.ws.sink.add(jsonEncode({
          'event': 'client-typing',
          'channel': 'private-room.1',
          'data': {'user': 'Alice'},
        }));

        final whisper = await c2.queue.next;
        expect(whisper['event'], 'client-typing');
        expect(whisper['channel'], 'private-room.1');
      } finally {
        await c1.queue.cancel();
        await c2.queue.cancel();
        await c1.ws.sink.close();
        await c2.ws.sink.close();
      }
    });

    test('tracks presence channel members and serves Pusher HTTP REST API', () async {
      final c1 = await connectClient();
      final c2 = await connectClient();
      try {
        final data1 = jsonEncode({'user_id': 'u1', 'user_info': {'name': 'Ada'}});
        final data2 = jsonEncode({'user_id': 'u2', 'user_info': {'name': 'Alan'}});

        c1.ws.sink.add(jsonEncode({
          'event': 'pusher:subscribe',
          'data': {
            'channel': 'presence-lobby',
            'auth': app.reverbApp.signChannelAuth(c1.socketId, 'presence-lobby', data1),
            'channel_data': data1,
          },
        }));
        final sub1 = await c1.queue.next;
        expect(sub1['event'], 'pusher_internal:subscription_succeeded');
        final sub1Data = jsonDecode(sub1['data'] as String) as Map<String, dynamic>;
        expect((sub1Data['presence'] as Map)['count'], 1);

        c2.ws.sink.add(jsonEncode({
          'event': 'pusher:subscribe',
          'data': {
            'channel': 'presence-lobby',
            'auth': app.reverbApp.signChannelAuth(c2.socketId, 'presence-lobby', data2),
            'channel_data': data2,
          },
        }));
        final addedForC1 = await c1.queue.next;
        expect(addedForC1['event'], 'pusher_internal:member_added');

        final sub2 = await c2.queue.next;
        expect(sub2['event'], 'pusher_internal:subscription_succeeded');
        final sub2Data = jsonDecode(sub2['data'] as String) as Map<String, dynamic>;
        expect((sub2Data['presence'] as Map)['count'], 2);

        // Query REST API: GET /apps/9001/channels
        final httpClient = HttpClient();
        try {
          const chPath = '/apps/9001/channels';
          final query = app.reverbApp.signApiQuery('GET', chPath);
          final req = await httpClient.getUrl(
            Uri(scheme: 'http', host: '127.0.0.1', port: port, path: chPath, queryParameters: query),
          );
          final res = await req.close();
          expect(res.statusCode, 200);
          final jsonBody = jsonDecode(await utf8.decodeStream(res)) as Map<String, dynamic>;
          final channels = jsonBody['channels'] as Map<String, dynamic>;
          expect(channels.containsKey('presence-lobby'), isTrue);
          expect((channels['presence-lobby'] as Map)['user_count'], 2);
        } finally {
          httpClient.close();
        }

        // Trigger broadcast over signed HTTP REST API via standalone ReverbBroadcaster
        final remoteBroadcaster = ReverbBroadcaster(
          app: app.reverbApp,
          host: '127.0.0.1',
          port: port,
          scheme: 'http',
        );
        await remoteBroadcaster.broadcast(
          [const PresenceChannel('lobby')],
          'LobbyAlert',
          {'msg': 'Welcome'},
        );
        final alert = await c1.queue.next;
        expect(alert['event'], 'LobbyAlert');
      } finally {
        await c1.queue.cancel();
        await c2.queue.cancel();
        await c1.ws.sink.close();
        await c2.ws.sink.close();
      }
    });

    test('reverb:install Artisan command writes REVERB_* variables to .env', () async {
      final out = CommandOutput(writeToStdout: false);
      final code = await Artisan.call('reverb:install', output: out);
      expect(code, 0);
      final envContent = File(app.path('.env')).readAsStringSync();
      expect(envContent, contains('REVERB_APP_ID='));
      expect(envContent, contains('REVERB_APP_KEY='));
      expect(envContent, contains('REVERB_APP_SECRET='));
    });
  });
}

/// Minimal StreamQueue helper for deterministic WebSocket frame assertions.
class StreamQueue<T> {
  final StreamSubscription<T> _sub;
  final List<T> _buffer = [];
  final List<Completer<T>> _waiters = [];

  StreamQueue(Stream<T> stream) : _sub = stream.listen(null) {
    _sub.onData((item) {
      if (_waiters.isNotEmpty) {
        _waiters.removeAt(0).complete(item);
      } else {
        _buffer.add(item);
      }
    });
  }

  Future<T> get next {
    if (_buffer.isNotEmpty) {
      return Future.value(_buffer.removeAt(0));
    }
    final c = Completer<T>();
    _waiters.add(c);
    return c.future.timeout(const Duration(seconds: 5));
  }

  Future<void> cancel() => _sub.cancel();
}
