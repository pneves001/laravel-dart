/// Laravel Reverb WebSocket Connection & Pusher Protocol handler.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'channels.dart';
import 'reverb_app.dart';

/// Represents an active WebSocket connection on the Reverb server.
class ReverbConnection {
  final String socketId;
  final ReverbApp app;
  final WebSocketChannel socket;
  DateTime lastSeenAt;
  bool _closed = false;

  static final Random _rng = Random.secure();

  ReverbConnection({
    required this.app,
    required this.socket,
    String? socketId,
  })  : socketId = socketId ?? _generateSocketId(),
        lastSeenAt = DateTime.now();

  static String _generateSocketId() {
    final first = 100000000 + _rng.nextInt(899999999);
    final second = 100000000 + _rng.nextInt(899999999);
    return '$first.$second';
  }

  bool get isClosed => _closed;

  void touch() => lastSeenAt = DateTime.now();

  /// Send a Pusher protocol frame to this client.
  void send(String event, [dynamic data, String? legacyChannel]) {
    _sendFrame(event, data, legacyChannel);
  }

  void sendToChannel(String event, dynamic data, {String? channel}) {
    _sendFrame(event, data, channel);
  }

  void _sendFrame(String event, dynamic data, String? channel) {
    if (_closed) return;
    final payload = <String, dynamic>{
      'event': event,
      if (channel != null) 'channel': channel,
      if (data != null) 'data': data is String ? data : jsonEncode(data),
    };
    socket.sink.add(jsonEncode(payload));
  }

  void sendError(String message, {int? code}) {
    _sendFrame(
      'pusher:error',
      {
        'message': message,
        if (code != null) 'code': code,
      },
      null,
    );
  }

  void sendConnectionEstablished() {
    _sendFrame(
      'pusher:connection_established',
      {
        'socket_id': socketId,
        'activity_timeout': app.activityTimeout.inSeconds,
      },
      null,
    );
  }

  Future<void> close([int? code, String? reason]) async {
    if (_closed) return;
    _closed = true;
    await socket.sink.close(code, reason);
  }
}

/// Processes incoming Pusher WebSocket protocol messages (`Laravel\Reverb\Protocols\Pusher\EventHandler`).
class PusherProtocolHandler {
  final ReverbChannelManager channelManager;

  PusherProtocolHandler(this.channelManager);

  void handleConnection(ReverbConnection connection) {
    channelManager.registerConnection(connection);
    connection.sendConnectionEstablished();
  }

  void handleMessage(ReverbConnection connection, dynamic rawMessage) {
    connection.touch();
    if (rawMessage is! String) return;
    if (rawMessage.length > connection.app.maxMessageSize) {
      connection.sendError('Message exceeds maximum allowed size.', code: 4301);
      return;
    }

    final Map<String, dynamic> frame;
    try {
      final decoded = jsonDecode(rawMessage);
      if (decoded is! Map<String, dynamic>) return;
      frame = decoded;
    } catch (_) {
      connection.sendError('Invalid JSON payload.', code: 4200);
      return;
    }

    final event = frame['event']?.toString();
    if (event == null || event.isEmpty) return;

    final rawData = frame['data'];
    final dataMap = _decodeDataMap(rawData);

    switch (event) {
      case 'pusher:ping':
        connection.send('pusher:pong', const <String, dynamic>{});
      case 'pusher:subscribe':
        _handleSubscribe(connection, dataMap);
      case 'pusher:unsubscribe':
        _handleUnsubscribe(connection, dataMap);
      default:
        if (event.startsWith('client-')) {
          _handleClientEvent(connection, event, frame['channel']?.toString(), rawData);
        }
    }
  }

  void handleDisconnect(ReverbConnection connection) {
    channelManager.unsubscribeAll(connection);
  }

  void _handleSubscribe(ReverbConnection connection, Map<String, dynamic> data) {
    final channelName = data['channel']?.toString();
    if (channelName == null || channelName.isEmpty) {
      connection.sendError('Missing channel name.', code: 4009);
      return;
    }

    try {
      final channel = channelManager.subscribe(
        connection,
        channelName,
        auth: data['auth']?.toString(),
        channelData: data['channel_data']?.toString(),
      );

      final responseData = channel is ReverbPresenceChannel
          ? channel.presenceData()
          : const <String, dynamic>{};

      connection.sendToChannel(
        'pusher_internal:subscription_succeeded',
        responseData,
        channel: channelName,
      );
    } on ReverbChannelAuthException catch (e) {
      connection.sendError(e.message, code: 4009);
    } catch (e) {
      connection.sendError('Subscription failed: $e', code: 4000);
    }
  }

  void _handleUnsubscribe(ReverbConnection connection, Map<String, dynamic> data) {
    final channelName = data['channel']?.toString();
    if (channelName == null || channelName.isEmpty) return;
    channelManager.unsubscribe(connection, channelName);
  }

  void _handleClientEvent(
    ReverbConnection connection,
    String event,
    String? channelName,
    dynamic data,
  ) {
    if (!connection.app.enableClientMessages) return;
    if (channelName == null ||
        (!channelName.startsWith('private-') &&
            !channelName.startsWith('presence-'))) {
      return;
    }
    final channel = channelManager.find(connection.app.id, channelName);
    if (channel == null || !channel.containsSocket(connection.socketId)) {
      return;
    }
    channel.broadcast(event, data, exceptSocketId: connection.socketId);
  }

  Map<String, dynamic> _decodeDataMap(dynamic rawData) {
    if (rawData is Map<String, dynamic>) return rawData;
    if (rawData is String && rawData.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawData);
        if (decoded is Map<String, dynamic>) return decoded;
      } catch (_) {}
    }
    return const {};
  }
}
