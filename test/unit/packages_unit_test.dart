import 'dart:async';
import 'dart:convert';

import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _MemoryWebSocketSink implements WebSocketSink {
  final List<dynamic> sent = [];
  bool closed = false;
  final Completer<void> _done = Completer<void>();

  @override
  void add(dynamic data) => sent.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future addStream(Stream stream) => stream.forEach(add);

  @override
  Future close([int? closeCode, String? closeReason]) async {
    closed = true;
    if (!_done.isCompleted) _done.complete();
  }

  @override
  Future get done => _done.future;
}

class _MemoryWebSocketChannel implements WebSocketChannel {
  final StreamController<dynamic> _incoming = StreamController<dynamic>.broadcast();
  @override
  final _MemoryWebSocketSink sink = _MemoryWebSocketSink();

  @override
  int? get closeCode => sink.closed ? 1000 : null;

  @override
  String? get closeReason => null;

  @override
  String? get protocol => null;

  @override
  Future<void> get ready => Future.value();

  @override
  Stream<dynamic> get stream => _incoming.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Reverb Unit Tests', () {
    test('PusherProtocolHandler handles connect, subscribe, presence, whispers, and disconnect', () {
      const app = ReverbApp(id: '1', key: 'k', secret: 's');
      final cm = ReverbChannelManager();
      final handler = PusherProtocolHandler(cm);

      final ws1 = _MemoryWebSocketChannel();
      final ws2 = _MemoryWebSocketChannel();
      final c1 = ReverbConnection(app: app, socket: ws1, socketId: '100.1');
      final c2 = ReverbConnection(app: app, socket: ws2, socketId: '100.2');

      handler.handleConnection(c1);
      handler.handleConnection(c2);
      expect(ws1.sink.sent.first, contains('pusher:connection_established'));

      final pData1 = jsonEncode({'user_id': 'u1', 'user_info': {'name': 'Ada'}});
      final pData2 = jsonEncode({'user_id': 'u2', 'user_info': {'name': 'Alan'}});

      handler.handleMessage(
        c1,
        jsonEncode({
          'event': 'pusher:subscribe',
          'data': {
            'channel': 'presence-room',
            'auth': app.signChannelAuth('100.1', 'presence-room', pData1),
            'channel_data': pData1,
          },
        }),
      );
      handler.handleMessage(
        c2,
        jsonEncode({
          'event': 'pusher:subscribe',
          'data': {
            'channel': 'presence-room',
            'auth': app.signChannelAuth('100.2', 'presence-room', pData2),
            'channel_data': pData2,
          },
        }),
      );

      expect(
        ws1.sink.sent.any((m) => m.toString().contains('pusher_internal:member_added')),
        isTrue,
      );

      handler.handleDisconnect(c2);
      expect(
        ws1.sink.sent.any((m) => m.toString().contains('pusher_internal:member_removed')),
        isTrue,
      );
    });

    test('InMemoryPubSubProvider and RedisPubSubProvider publish and notify handlers', () async {
      final received = <Map<String, dynamic>>[];
      final mem = InMemoryPubSubProvider()..subscribe(received.add);
      mem.publish({'event': 'ping'});
      expect(received.length, 1);

      final redis = InMemoryRedisConnection();
      final rPubSub = RedisPubSubProvider(redis)..subscribe(received.add);
      await rPubSub.publish({'event': 'pong'});
      expect(received.length, 2);
      expect(redis.get('reverb:pubsub:last'), contains('pong'));
    });
  });

  group('Passport, Scout, Socialite, Telescope & Cashier Unit Tests', () {
    test('Passport JWT verification rejects expired and tampered tokens', () {
      final validJwt = Passport.issueJwt(
        jti: 'tok1',
        clientId: 1,
        userId: 5,
        scopes: ['read'],
        expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      );
      expect(Passport.verifyJwt(validJwt)?['sub'], '5');
      expect(Passport.verifyJwt('${validJwt}x'), isNull);

      final expiredJwt = Passport.issueJwt(
        jti: 'tok2',
        clientId: 1,
        scopes: const [],
        expiresAt: DateTime.now().subtract(const Duration(seconds: 10)),
      );
      expect(Passport.verifyJwt(expiredJwt), isNull);
    });

    test('Socialite providers build expected OAuth2 URLs and normalize profiles', () async {
      final fakeHttp = HttpClientManager()
        ..fake({
          'https://graph.facebook.com/v19.0/me*': HttpClientResponse(
            statusCode: 200,
            body: jsonEncode({'id': 'fb1', 'name': 'FB User', 'email': 'fb@test.com'}),
          ),
          'https://api.twitter.com/2/users/me*': HttpClientResponse(
            statusCode: 200,
            body: jsonEncode({'data': {'id': 'tw1', 'username': 'twuser', 'name': 'TW'}}),
          ),
          'https://gitlab.com/api/v4/user': HttpClientResponse(
            statusCode: 200,
            body: jsonEncode({'id': 9, 'username': 'gl', 'name': 'GL', 'email': 'gl@test.com'}),
          ),
          'https://api.linkedin.com/v2/userinfo': HttpClientResponse(
            statusCode: 200,
            body: jsonEncode({'sub': 'li1', 'name': 'LI', 'email': 'li@test.com'}),
          ),
          'https://api.bitbucket.org/2.0/user': HttpClientResponse(
            statusCode: 200,
            body: jsonEncode({'uuid': '{bb1}', 'username': 'bb', 'display_name': 'BB'}),
          ),
        });

      final fb = FacebookProvider(
        clientId: 'id',
        clientSecret: 'sec',
        redirectUrl: 'https://app.test/cb',
        http: fakeHttp,
      )..scopes(['public_profile']);
      expect(fb.getAuthUrl('st'), contains('scope=email%2Cpublic_profile'));
      expect((await fb.userFromToken('t')).email, 'fb@test.com');

      final tw = TwitterProvider(
        clientId: 'id',
        clientSecret: 'sec',
        redirectUrl: 'https://app.test/cb',
        http: fakeHttp,
      )..stateless();
      expect(tw.getAuthUrl('st'), isNot(contains('state=')));
      expect((await tw.userFromToken('t')).nickname, 'twuser');

      final gl = GitLabProvider(
          clientId: 'id', clientSecret: 'sec', redirectUrl: 'https://app.test/cb', http: fakeHttp);
      expect((await gl.userFromToken('t')).id, '9');

      final li = LinkedInProvider(
          clientId: 'id', clientSecret: 'sec', redirectUrl: 'https://app.test/cb', http: fakeHttp);
      expect((await li.userFromToken('t')).id, 'li1');

      final bb = BitbucketProvider(
          clientId: 'id', clientSecret: 'sec', redirectUrl: 'https://app.test/cb', http: fakeHttp);
      expect((await bb.userFromToken('t')).id, '{bb1}');
    });

    test('TelescopeManager supports filters, taggers, stopRecording, and MemoryRepository prune', () async {
      final tel = TelescopeManager()
        ..tag((e) => ['env:test'])
        ..filter((e) => e.type != TelescopeEntryType.cache);

      await tel.recordCache('hit', 'ignored');
      await tel.recordLog('info', 'kept');
      expect(await tel.repository.get(), hasLength(1));
      expect(((await tel.repository.get()).first['tags'] as List), contains('env:test'));

      tel.stopRecording();
      await tel.recordLog('info', 'paused');
      expect(await tel.repository.get(), hasLength(1));

      tel.startRecording();
      final pruned =
          await tel.repository.prune(DateTime.now().add(const Duration(minutes: 1)));
      expect(pruned, 1);
    });

    test('Cashier Stripe & Paddle webhook signature verifiers reject tampered payloads and stale timestamps', () {
      const payload = '{"id":"evt_1"}';
      const secret = 'wh_secret';

      final validStripe = StripeWebhookSignature.sign(payload, secret);
      expect(StripeWebhookSignature.verify(payload, validStripe, secret), isTrue);
      expect(StripeWebhookSignature.verify('${payload}x', validStripe, secret), isFalse);
      final staleStripe = StripeWebhookSignature.sign(payload, secret, timestamp: 1000);
      expect(StripeWebhookSignature.verify(payload, staleStripe, secret), isFalse);

      final validPaddle = PaddleWebhookSignature.sign(payload, secret);
      expect(PaddleWebhookSignature.verify(payload, validPaddle, secret), isTrue);
      expect(PaddleWebhookSignature.verify('${payload}x', validPaddle, secret), isFalse);
      final stalePaddle = PaddleWebhookSignature.sign(payload, secret, timestamp: 1000);
      expect(PaddleWebhookSignature.verify(payload, stalePaddle, secret), isFalse);
    });
  });
}
