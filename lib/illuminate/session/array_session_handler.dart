part of 'session.dart';

/// In-memory session handler (`array` driver).
class ArraySessionHandler implements SessionHandlerContract {
  final Map<String, String> _storage = {};

  @override
  bool open(String savePath, String name) => true;

  @override
  bool close() => true;

  @override
  String read(String sessionId) => _storage[sessionId] ?? '';

  @override
  bool write(String sessionId, String data) {
    _storage[sessionId] = data;
    return true;
  }

  @override
  bool destroy(String sessionId) {
    _storage.remove(sessionId);
    return true;
  }

  @override
  int gc(int maxLifetime) => 0;
}
