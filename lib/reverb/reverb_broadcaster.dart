/// ReverbBroadcaster bridging Laravel's BroadcastManager to a ReverbServer.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../illuminate/broadcasting/broadcasting.dart';
import 'reverb_app.dart';
import 'server.dart';

/// Broadcaster driver (`reverb`) matching `Illuminate\Broadcasting\Broadcasters\PusherBroadcaster`.
///
/// Can broadcast directly to an in-process [ReverbServer] or over signed HTTP
/// (`POST /apps/{appId}/events`) to a standalone Reverb server.
class ReverbBroadcaster implements Broadcaster {
  final ReverbApp app;
  final String host;
  final int port;
  final String scheme;
  ReverbServer? localServer;

  ReverbBroadcaster({
    required this.app,
    this.host = '127.0.0.1',
    this.port = 8080,
    this.scheme = 'http',
    this.localServer,
  });

  /// Sign a private or presence channel auth request from a client (`/broadcasting/auth`).
  Map<String, dynamic> auth(
    String socketId,
    String channelName, {
    Map<String, dynamic>? presenceUser,
  }) {
    if (channelName.startsWith('presence-') && presenceUser != null) {
      final channelData = jsonEncode(presenceUser);
      final signature =
          app.signChannelAuth(socketId, channelName, channelData);
      return {
        'auth': signature,
        'channel_data': channelData,
      };
    }
    return {
      'auth': app.signChannelAuth(socketId, channelName),
    };
  }

  @override
  Future<void> broadcast(
    List<Channel> channels,
    String event,
    Map<String, dynamic> payload,
  ) async {
    final channelNames = channels.map((c) => c.name).toList();
    if (channelNames.isEmpty) return;

    final socketId = payload['socket']?.toString();
    final eventData = Map<String, dynamic>.from(payload)..remove('socket');

    if (localServer != null && localServer!.isRunning) {
      localServer!.dispatchEvent(
        app,
        channelNames,
        event,
        eventData,
        exceptSocketId: socketId,
      );
      return;
    }

    final apiPath = '/apps/${app.id}/events';
    final body = jsonEncode({
      'name': event,
      'channels': channelNames,
      'data': jsonEncode(eventData),
      if (socketId != null) 'socket_id': socketId,
    });

    final query = app.signApiQuery('POST', apiPath, body: body);
    final uri = Uri(
      scheme: scheme,
      host: host,
      port: port,
      path: apiPath,
      queryParameters: query,
    );

    final client = HttpClient();
    try {
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      req.write(body);
      final resp = await req.close();
      if (resp.statusCode >= 400) {
        final errBody = await utf8.decodeStream(resp);
        throw HttpException(
          'Reverb broadcast failed (${resp.statusCode}): $errBody',
          uri: uri,
        );
      }
      await resp.drain<void>();
    } finally {
      client.close();
    }
  }
}
