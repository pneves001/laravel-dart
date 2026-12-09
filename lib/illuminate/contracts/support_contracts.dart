part of 'contracts.dart';

/// Configuration repository contract (Illuminate\Contracts\Config\Repository).
abstract class ConfigRepositoryContract {
  bool has(String key);
  T? get<T>(String key, [T? defaultValue]);
  void set(String key, dynamic value);
  Map<String, dynamic> all();
  void prepend(String key, dynamic value);
  void push(String key, dynamic value);
}

/// Event dispatcher contract (Illuminate\Contracts\Events\Dispatcher).
abstract class EventDispatcherContract {
  void listen(Object events, Function listener);
  bool hasListeners(String eventName);
  List<dynamic> dispatch(Object event, [dynamic payload, bool halt = false]);
  dynamic until(Object event, [dynamic payload]);
  void forget(String event);
}

/// Hasher contract (Illuminate\Contracts\Hashing\Hasher).
abstract class HasherContract {
  String make(String value, [Map<String, dynamic> options = const {}]);
  bool check(String value, String hashedValue, [Map<String, dynamic> options = const {}]);
  bool needsRehash(String hashedValue, [Map<String, dynamic> options = const {}]);
  Map<String, dynamic> info(String hashedValue);
}

/// Encrypter contract (Illuminate\Contracts\Encryption\Encrypter).
abstract class EncrypterContract {
  String encrypt(dynamic value, [bool serialize = true]);
  String encryptString(String value);
  dynamic decrypt(String payload, [bool unserialize = true]);
  String decryptString(String payload);
  List<int> getKey();
}

/// MessageProvider contract (Illuminate\Contracts\Support\MessageProvider).
abstract class MessageProviderContract {
  Map<String, List<String>> getMessages();
}

/// Arrayable contract (Illuminate\Contracts\Support\Arrayable).
abstract class Arrayable {
  Map<String, dynamic> toArray();
}

/// Jsonable contract (Illuminate\Contracts\Support\Jsonable).
abstract class Jsonable {
  String toJson();
}

/// Renderable contract (Illuminate\Contracts\Support\Renderable).
abstract class Renderable {
  FutureOr<String> render();
}
