part of '../redis.dart';

/// Real TCP Redis connection backed by `package:redis`.
class TcpRedisConnection implements RedisConnection {
  final String host;
  final int port;
  final String? password;
  final int database;
  final resp.RedisConnection _client = resp.RedisConnection();
  resp.Command? _cmd;

  TcpRedisConnection({
    this.host = '127.0.0.1',
    this.port = 6379,
    this.password,
    this.database = 0,
  });

  Future<resp.Command> _command() async {
    if (_cmd != null) return _cmd!;
    final cmd = await _client.connect(host, port);
    if (password != null && password!.isNotEmpty) {
      await cmd.send_object(['AUTH', password!]);
    }
    if (database != 0) {
      await cmd.send_object(['SELECT', database]);
    }
    _cmd = cmd;
    return cmd;
  }

  @override
  Future<String?> get(String key) async {
    final cmd = await _command();
    final res = await cmd.send_object(['GET', key]);
    return res?.toString();
  }

  @override
  Future<void> set(String key, String value, [int? ttlSeconds]) async {
    final cmd = await _command();
    if (ttlSeconds != null) {
      await cmd.send_object(['SETEX', key, ttlSeconds, value]);
    } else {
      await cmd.send_object(['SET', key, value]);
    }
  }

  @override
  Future<int> del(String key) async {
    final cmd = await _command();
    final res = await cmd.send_object(['DEL', key]);
    return (res as num?)?.toInt() ?? 0;
  }

  @override
  Future<bool> exists(String key) async {
    final cmd = await _command();
    final res = await cmd.send_object(['EXISTS', key]);
    return ((res as num?)?.toInt() ?? 0) > 0;
  }

  @override
  Future<int> incr(String key, [int by = 1]) async {
    final cmd = await _command();
    final res = await cmd.send_object(['INCRBY', key, by]);
    return (res as num).toInt();
  }

  @override
  Future<int> decr(String key, [int by = 1]) => incr(key, -by);

  @override
  Future<void> flushdb() async {
    final cmd = await _command();
    await cmd.send_object(['FLUSHDB']);
  }

  @override
  Future<void> close() async {
    if (_cmd != null) {
      await _client.close();
      _cmd = null;
    }
  }
}
