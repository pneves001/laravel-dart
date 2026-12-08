import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

/// Parsed broadcast event delivered over Laravel Reverb's Pusher-compatible WebSocket protocol.
class ReverbEvent {
  final String event;
  final String? channel;
  final dynamic data;

  const ReverbEvent({
    required this.event,
    this.channel,
    this.data,
  });
}

/// Real-time Flutter WebSocket client for Laravel Reverb (`ws(s)://host:port/app/{key}`).
class LaravelReverbClient {
  final String host;
  final int port;
  final String appKey;
  final bool useTls;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  final StreamController<ReverbEvent> _events = StreamController<ReverbEvent>.broadcast();
  Completer<String>? _connectedCompleter;
  String? _socketId;

  LaravelReverbClient({
    required this.host,
    this.port = 8080,
    required this.appKey,
    this.useTls = false,
  });

  String? get socketId => _socketId;
  bool get isConnected => _socketId != null;
  Stream<ReverbEvent> get events => _events.stream;

  Uri get uri => Uri(
        scheme: useTls ? 'wss' : 'ws',
        host: host,
        port: port,
        path: '/app/$appKey',
        queryParameters: const {
          'protocol': '7',
          'client': 'flutter',
          'version': '1.0.0',
        },
      );

  Future<String> connect({WebSocketChannel? channelOverride}) async {
    _connectedCompleter = Completer<String>();
    _channel = channelOverride ?? WebSocketChannel.connect(uri);
    _sub = _channel!.stream.listen(
      _onMessage,
      onError: (Object err) {
        if (_connectedCompleter != null && !_connectedCompleter!.isCompleted) {
          _connectedCompleter!.completeError(err);
        }
      },
      onDone: () {
        _socketId = null;
      },
    );
    return _connectedCompleter!.future;
  }

  void _onMessage(dynamic raw) {
    final decoded = jsonDecode(raw.toString()) as Map<String, dynamic>;
    final event = decoded['event']?.toString() ?? '';
    final channel = decoded['channel']?.toString();
    var data = decoded['data'];
    if (data is String && (data.startsWith('{') || data.startsWith('['))) {
      try {
        data = jsonDecode(data);
      } catch (_) {}
    }

    if (event == 'pusher:connection_established') {
      final sid = (data is Map ? data['socket_id']?.toString() : null) ?? '';
      _socketId = sid;
      if (_connectedCompleter != null && !_connectedCompleter!.isCompleted) {
        _connectedCompleter!.complete(sid);
      }
    } else if (event == 'pusher:ping') {
      _send({'event': 'pusher:pong', 'data': {}});
    }

    _events.add(ReverbEvent(event: event, channel: channel, data: data));
  }

  void subscribe(String channel, {String? auth, String? channelData}) {
    _send({
      'event': 'pusher:subscribe',
      'data': {
        'channel': channel,
        if (auth != null) 'auth': auth,
        if (channelData != null) 'channel_data': channelData,
      },
    });
  }

  void unsubscribe(String channel) {
    _send({
      'event': 'pusher:unsubscribe',
      'data': {'channel': channel},
    });
  }

  void whisper(String channel, String clientEventName, dynamic payload) {
    final eventName = clientEventName.startsWith('client-')
        ? clientEventName
        : 'client-$clientEventName';
    _send({
      'event': eventName,
      'channel': channel,
      'data': payload,
    });
  }

  void _send(Map<String, dynamic> frame) {
    _channel?.sink.add(jsonEncode(frame));
  }

  Future<void> disconnect() async {
    await _sub?.cancel();
    await _channel?.sink.close();
    _socketId = null;
  }

  Future<void> dispose() async {
    await disconnect();
    await _events.close();
  }
}
