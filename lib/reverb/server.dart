/// Laravel Reverb WebSocket & Pusher HTTP REST Server (`Laravel\Reverb\Servers\Reverb`).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'channels.dart';
import 'connection.dart';
import 'pubsub.dart';
import 'reverb_app.dart';

/// Laravel Reverb WebSocket & HTTP API server.
class ReverbServer {
  final ReverbAppProvider appProvider;
  final ReverbChannelManager channelManager;
  final ReverbPubSubProvider pubSub;
  late final PusherProtocolHandler protocolHandler;

  HttpServer? _httpServer;

  ReverbServer({
    required this.appProvider,
    ReverbChannelManager? channelManager,
    ReverbPubSubProvider? pubSub,
  })  : channelManager = channelManager ?? ReverbChannelManager(),
        pubSub = pubSub ?? InMemoryPubSubProvider() {
    protocolHandler = PusherProtocolHandler(this.channelManager);
    this.pubSub.subscribe(_handlePubSubPayload);
  }

  bool get isRunning => _httpServer != null;
  int? get port => _httpServer?.port;
  String? get host => _httpServer?.address.host;

  /// Broadcast an event locally (and optionally via PubSub) to all subscribers.
  void dispatchEvent(
    ReverbApp app,
    List<String> channels,
    String event,
    dynamic data, {
    String? exceptSocketId,
    bool publishToCluster = false,
  }) {
    for (final channelName in channels) {
      final channel = channelManager.find(app.id, channelName);
      channel?.broadcast(event, data, exceptSocketId: exceptSocketId);
    }

    if (publishToCluster) {
      pubSub.publish({
        'type': 'message',
        'app_id': app.id,
        'channels': channels,
        'event': event,
        'data': data,
        if (exceptSocketId != null) 'socket_id': exceptSocketId,
      });
    }
  }

  void _handlePubSubPayload(Map<String, dynamic> payload) {
    if (payload['type'] != 'message') return;
    final appId = payload['app_id']?.toString();
    if (appId == null) return;
    final app = appProvider.findById(appId);
    if (app == null) return;
    final channels = (payload['channels'] as List?)?.cast<String>() ?? const [];
    final event = payload['event']?.toString();
    if (event == null) return;
    dispatchEvent(
      app,
      channels,
      event,
      payload['data'],
      exceptSocketId: payload['socket_id']?.toString(),
      publishToCluster: false,
    );
  }

  /// Build the Shelf HTTP + WebSocket handler.
  shelf.Handler toShelfHandler() {
    return (shelf.Request request) async {
      final path = '/${request.url.path}';

      // Health check (/up)
      if (request.method == 'GET' && path == '/up') {
        return shelf.Response.ok(
          jsonEncode({'status': 'ok'}),
          headers: {'content-type': 'application/json'},
        );
      }

      // WebSocket endpoint: /app/{key}
      if (request.method == 'GET' && path.startsWith('/app/')) {
        final appKey = path.substring(5).split('/').first;
        final app = appProvider.findByKey(appKey);
        if (app == null) {
          return shelf.Response.notFound(
            jsonEncode({'error': 'Unknown Reverb application key [$appKey].'}),
            headers: {'content-type': 'application/json'},
          );
        }

        final origins = app.allowedOrigins.contains('*')
            ? null
            : app.allowedOrigins;

        final wsHandler = webSocketHandler(
          (WebSocketChannel ws, String? protocol) {
            if (channelManager.totalConnectionsForApp(app.id) >=
                app.maxConnections) {
              ws.sink.add(jsonEncode({
                'event': 'pusher:error',
                'data': jsonEncode({
                  'message': 'Application is over connection quota.',
                  'code': 4004,
                }),
              }));
              ws.sink.close(4004, 'Over connection quota');
              return;
            }

            final conn = ReverbConnection(app: app, socket: ws);
            protocolHandler.handleConnection(conn);

            ws.stream.listen(
              (message) => protocolHandler.handleMessage(conn, message),
              onDone: () => protocolHandler.handleDisconnect(conn),
              onError: (_) => protocolHandler.handleDisconnect(conn),
            );
          },
          allowedOrigins: origins,
          pingInterval: app.pingInterval,
        );
        return wsHandler(request);
      }

      // Pusher HTTP REST API: /apps/{appId}/...
      if (path.startsWith('/apps/')) {
        return _handlePusherApi(request, path);
      }

      return shelf.Response.notFound('Not Found');
    };
  }

  Future<shelf.Response> _handlePusherApi(
      shelf.Request request, String path) async {
    final segments = path.split('/').where((s) => s.isNotEmpty).toList();
    // Expect: ['apps', appId, ...]
    if (segments.length < 3 || segments[0] != 'apps') {
      return _jsonError(404, 'Not Found');
    }

    final appId = segments[1];
    final app = appProvider.findById(appId);
    if (app == null) {
      return _jsonError(404, 'Application [$appId] not found.');
    }

    final body = await request.readAsString();
    final authorized = app.verifyApiRequest(
      request.method,
      path,
      request.url.queryParameters,
      body: body.isEmpty ? null : body,
    );
    if (!authorized) {
      return _jsonError(401, 'Invalid Pusher API authentication signature.');
    }

    // POST /apps/{appId}/events
    if (request.method == 'POST' &&
        segments.length == 3 &&
        segments[2] == 'events') {
      return _handleTriggerEvent(app, body);
    }

    // GET /apps/{appId}/channels
    if (request.method == 'GET' &&
        segments.length == 3 &&
        segments[2] == 'channels') {
      final prefix = request.url.queryParameters['filter_by_prefix'];
      final channels = channelManager.allForApp(app.id, prefixFilter: prefix);
      final map = <String, dynamic>{};
      channels.forEach((name, ch) {
        map[name] = ch.info();
      });
      return _jsonOk({'channels': map});
    }

    // GET /apps/{appId}/channels/{channelName}
    if (request.method == 'GET' &&
        segments.length == 4 &&
        segments[2] == 'channels') {
      final channelName = Uri.decodeComponent(segments[3]);
      final channel = channelManager.find(app.id, channelName);
      if (channel == null || channel.isEmpty) {
        return _jsonOk({'occupied': false});
      }
      return _jsonOk(channel.info());
    }

    // GET /apps/{appId}/channels/{channelName}/users
    if (request.method == 'GET' &&
        segments.length == 5 &&
        segments[2] == 'channels' &&
        segments[4] == 'users') {
      final channelName = Uri.decodeComponent(segments[3]);
      final channel = channelManager.find(app.id, channelName);
      if (channel is! ReverbPresenceChannel) {
        return _jsonOk({'users': const <Map<String, dynamic>>[]});
      }
      return _jsonOk({'users': channel.users()});
    }

    return _jsonError(404, 'Endpoint not found.');
  }

  shelf.Response _handleTriggerEvent(ReverbApp app, String body) {
    final Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      return _jsonError(400, 'Invalid JSON body.');
    }

    final eventName = decoded['name']?.toString();
    final data = decoded['data'];
    final socketId = decoded['socket_id']?.toString();
    final channelsRaw = decoded['channels'] ??
        (decoded['channel'] != null ? [decoded['channel']] : null);

    if (eventName == null ||
        eventName.isEmpty ||
        channelsRaw is! List ||
        channelsRaw.isEmpty) {
      return _jsonError(400, 'Both "name" and "channels" are required.');
    }

    final channels = channelsRaw.map((c) => c.toString()).toList();
    dispatchEvent(
      app,
      channels,
      eventName,
      data,
      exceptSocketId: socketId,
      publishToCluster: false,
    );
    return _jsonOk(const <String, dynamic>{});
  }

  Future<HttpServer> start({String host = '0.0.0.0', int port = 8080}) async {
    _httpServer = await shelf_io.serve(toShelfHandler(), host, port);
    return _httpServer!;
  }

  Future<void> stop({bool force = false}) async {
    await pubSub.disconnect();
    await _httpServer?.close(force: force);
    _httpServer = null;
  }

  static shelf.Response _jsonOk(Map<String, dynamic> data) => shelf.Response.ok(
        jsonEncode(data),
        headers: {'content-type': 'application/json'},
      );

  static shelf.Response _jsonError(int status, String message) =>
      shelf.Response(
        status,
        body: jsonEncode({'error': message}),
        headers: {'content-type': 'application/json'},
      );
}
