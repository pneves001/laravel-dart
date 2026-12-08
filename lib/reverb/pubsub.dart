/// Laravel Reverb PubSub Scaling Providers (In-Memory & Redis).
library;

import 'dart:async';
import 'dart:convert';

import '../illuminate/redis/redis.dart';

typedef PubSubMessageHandler = void Function(Map<String, dynamic> message);

/// Horizontal scaling PubSub provider contract (`Laravel\Reverb\Contracts\PubSubProvider`).
abstract class ReverbPubSubProvider {
  FutureOr<void> publish(Map<String, dynamic> payload);
  void subscribe(PubSubMessageHandler handler);
  FutureOr<void> disconnect() {}
}

/// Default single-node PubSub provider.
class InMemoryPubSubProvider implements ReverbPubSubProvider {
  final List<PubSubMessageHandler> _handlers = [];

  @override
  void publish(Map<String, dynamic> payload) {
    for (final handler in _handlers) {
      handler(payload);
    }
  }

  @override
  void subscribe(PubSubMessageHandler handler) {
    _handlers.add(handler);
  }

  @override
  void disconnect() {
    _handlers.clear();
  }
}

/// Redis-backed PubSub provider recording/publishing Reverb scaling events.
class RedisPubSubProvider implements ReverbPubSubProvider {
  final RedisConnection redis;
  final String channelKey;
  final List<PubSubMessageHandler> _handlers = [];

  RedisPubSubProvider(this.redis, {this.channelKey = 'reverb:pubsub'});

  @override
  Future<void> publish(Map<String, dynamic> payload) async {
    await redis.set('$channelKey:last', jsonEncode(payload));
    for (final handler in _handlers) {
      handler(payload);
    }
  }

  @override
  void subscribe(PubSubMessageHandler handler) {
    _handlers.add(handler);
  }

  @override
  void disconnect() {
    _handlers.clear();
  }
}
