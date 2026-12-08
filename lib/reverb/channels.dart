/// Laravel Reverb Channels & Channel Manager (Public, Private, Presence).
library;

import 'dart:convert';

import 'connection.dart';
import 'reverb_app.dart';

/// Presence member record stored per socket in a `presence-*` channel.
class PresenceMember {
  final String userId;
  final Map<String, dynamic> userInfo;

  const PresenceMember({
    required this.userId,
    this.userInfo = const {},
  });

  Map<String, dynamic> toMap() => {
        'user_id': userId,
        'user_info': userInfo,
      };
}

/// Represents a Reverb channel (public, `private-*`, or `presence-*`).
class ReverbChannel {
  final String name;
  final Map<String, ReverbConnection> _connections = {};

  ReverbChannel(this.name);

  bool get isPrivate => name.startsWith('private-');
  bool get isPresence => name.startsWith('presence-');
  bool get isPublic => !isPrivate && !isPresence;
  bool get requiresAuth => isPrivate || isPresence;

  List<ReverbConnection> get connections => _connections.values.toList();
  int get connectionCount => _connections.length;
  bool get isEmpty => _connections.isEmpty;

  bool containsSocket(String socketId) => _connections.containsKey(socketId);

  void subscribe(
    ReverbConnection connection, {
    String? auth,
    String? channelData,
  }) {
    if (requiresAuth) {
      final valid = connection.app.verifyChannelAuth(
        connection.socketId,
        name,
        auth,
        channelData,
      );
      if (!valid) {
        throw ReverbChannelAuthException('Invalid signature for channel [$name].');
      }
    }
    _connections[connection.socketId] = connection;
  }

  void unsubscribe(ReverbConnection connection) {
    _connections.remove(connection.socketId);
  }

  void broadcast(
    String event,
    dynamic data, {
    String? exceptSocketId,
  }) {
    for (final conn in _connections.values.toList()) {
      if (exceptSocketId != null && conn.socketId == exceptSocketId) {
        continue;
      }
      conn.sendToChannel(event, data, channel: name);
    }
  }

  Map<String, dynamic> info() => {
        'occupied': !isEmpty,
        'subscription_count': connectionCount,
      };
}

/// Private channel (`private-*`).
class ReverbPrivateChannel extends ReverbChannel {
  ReverbPrivateChannel(super.name);
}

/// Presence channel (`presence-*`) tracking unique user IDs and member metadata.
class ReverbPresenceChannel extends ReverbChannel {
  final Map<String, PresenceMember> _socketMembers = {};

  ReverbPresenceChannel(super.name);

  @override
  void subscribe(
    ReverbConnection connection, {
    String? auth,
    String? channelData,
  }) {
    super.subscribe(connection, auth: auth, channelData: channelData);
    if (channelData == null || channelData.isEmpty) {
      _connections.remove(connection.socketId);
      throw ReverbChannelAuthException(
          'Presence channel [$name] requires channel_data.');
    }

    final decoded = jsonDecode(channelData) as Map<String, dynamic>;
    final userId = decoded['user_id']?.toString();
    if (userId == null || userId.isEmpty) {
      _connections.remove(connection.socketId);
      throw ReverbChannelAuthException(
          'Presence channel_data must include user_id.');
    }
    final userInfo =
        (decoded['user_info'] as Map<String, dynamic>?) ?? const {};

    final alreadyPresent =
        _socketMembers.values.any((m) => m.userId == userId);

    _socketMembers[connection.socketId] =
        PresenceMember(userId: userId, userInfo: userInfo);

    if (!alreadyPresent) {
      broadcast(
        'pusher_internal:member_added',
        jsonEncode({'user_id': userId, 'user_info': userInfo}),
        exceptSocketId: connection.socketId,
      );
    }
  }

  @override
  void unsubscribe(ReverbConnection connection) {
    final removed = _socketMembers.remove(connection.socketId);
    super.unsubscribe(connection);
    if (removed != null) {
      final stillPresent =
          _socketMembers.values.any((m) => m.userId == removed.userId);
      if (!stillPresent) {
        broadcast(
          'pusher_internal:member_removed',
          jsonEncode({'user_id': removed.userId}),
        );
      }
    }
  }

  /// Build Pusher `presence` payload for `pusher_internal:subscription_succeeded`.
  Map<String, dynamic> presenceData() {
    final hash = <String, dynamic>{};
    final ids = <String>[];
    for (final member in _socketMembers.values) {
      if (!hash.containsKey(member.userId)) {
        ids.add(member.userId);
        hash[member.userId] = member.userInfo;
      }
    }
    return {
      'presence': {
        'ids': ids,
        'hash': hash,
        'count': ids.length,
      },
    };
  }

  List<Map<String, dynamic>> users() {
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final m in _socketMembers.values) {
      if (seen.add(m.userId)) {
        out.add({'id': m.userId});
      }
    }
    return out;
  }

  @override
  Map<String, dynamic> info() => {
        'occupied': !isEmpty,
        'subscription_count': connectionCount,
        'user_count': users().length,
      };
}

class ReverbChannelAuthException implements Exception {
  final String message;
  ReverbChannelAuthException(this.message);
  @override
  String toString() => 'ReverbChannelAuthException: $message';
}

/// Manages channels per Reverb application (`Laravel\Reverb\Protocols\Pusher\Channels\ChannelManager`).
class ReverbChannelManager {
  final Map<String, Map<String, ReverbChannel>> _appChannels = {};
  final Map<String, ReverbConnection> _sockets = {};

  void registerConnection(ReverbConnection connection) {
    _sockets[connection.socketId] = connection;
  }

  ReverbConnection? findConnection(String socketId) => _sockets[socketId];

  int totalConnectionsForApp(String appId) =>
      _sockets.values.where((c) => c.app.id == appId).length;

  ReverbChannel findOrCreate(ReverbApp app, String channelName) {
    final channels = _appChannels.putIfAbsent(app.id, () => {});
    return channels.putIfAbsent(channelName, () {
      if (channelName.startsWith('presence-')) {
        return ReverbPresenceChannel(channelName);
      }
      if (channelName.startsWith('private-')) {
        return ReverbPrivateChannel(channelName);
      }
      return ReverbChannel(channelName);
    });
  }

  ReverbChannel? find(String appId, String channelName) =>
      _appChannels[appId]?[channelName];

  Map<String, ReverbChannel> allForApp(String appId, {String? prefixFilter}) {
    final map = _appChannels[appId] ?? const {};
    final out = <String, ReverbChannel>{};
    map.forEach((name, ch) {
      if (!ch.isEmpty &&
          (prefixFilter == null || name.startsWith(prefixFilter))) {
        out[name] = ch;
      }
    });
    return out;
  }

  ReverbChannel subscribe(
    ReverbConnection connection,
    String channelName, {
    String? auth,
    String? channelData,
  }) {
    final channel = findOrCreate(connection.app, channelName);
    channel.subscribe(connection, auth: auth, channelData: channelData);
    return channel;
  }

  void unsubscribe(ReverbConnection connection, String channelName) {
    final channels = _appChannels[connection.app.id];
    final channel = channels?[channelName];
    if (channel == null) return;
    channel.unsubscribe(connection);
    if (channel.isEmpty) {
      channels!.remove(channelName);
    }
  }

  void unsubscribeAll(ReverbConnection connection) {
    _sockets.remove(connection.socketId);
    final channels = _appChannels[connection.app.id];
    if (channels == null) return;
    for (final name in channels.keys.toList()) {
      final ch = channels[name]!;
      if (ch.containsSocket(connection.socketId)) {
        ch.unsubscribe(connection);
        if (ch.isEmpty) {
          channels.remove(name);
        }
      }
    }
  }
}
