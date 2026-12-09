part of 'contracts.dart';

/// Session handler contract (SessionHandlerInterface).
abstract class SessionHandlerContract {
  FutureOr<bool> open(String savePath, String name);
  FutureOr<bool> close();
  FutureOr<String> read(String sessionId);
  FutureOr<bool> write(String sessionId, String data);
  FutureOr<bool> destroy(String sessionId);
  FutureOr<int> gc(int maxLifetime);
}
