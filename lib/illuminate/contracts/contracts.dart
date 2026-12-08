/// Core Illuminate contract interfaces ported to Dart.
library;

import 'dart:async';

/// Container contract (Illuminate\Contracts\Container\Container).
abstract class ContainerContract {
  bool bound(Object abstract);
  void bind(Object abstract, [Object? concrete, bool shared = false]);
  void singleton(Object abstract, [Object? concrete]);
  void scoped(Object abstract, [Object? concrete]);
  T instance<T>(Object abstract, T instance);
  void alias(Object abstract, String alias);
  T make<T>(Object abstract, [Map<String, dynamic> parameters = const {}]);
  bool has(Object id);
  void flush();
}

/// Exception thrown when a container binding cannot be resolved.
class BindingResolutionException implements Exception {
  final String message;
  BindingResolutionException(this.message);

  @override
  String toString() => 'BindingResolutionException: $message';
}

/// Exception thrown when an entry is not found in the container.
class EntryNotFoundException implements Exception {
  final String id;
  EntryNotFoundException(this.id);

  @override
  String toString() => 'EntryNotFoundException: Target [$id] is not bound.';
}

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

/// Pipeline contract (Illuminate\Contracts\Pipeline\Pipeline).
abstract class PipelineContract<T> {
  PipelineContract<T> send(T passable);
  PipelineContract<T> through(List<dynamic> pipes);
  PipelineContract<T> via(String method);
  FutureOr<R> then<R>(FutureOr<R> Function(T passable) destination);
}

/// Cache store contract (Illuminate\Contracts\Cache\Store).
abstract class CacheStoreContract {
  FutureOr<T?> get<T>(String key);
  FutureOr<Map<String, dynamic>> many(List<String> keys);
  FutureOr<bool> put(String key, dynamic value, int seconds);
  FutureOr<bool> putMany(Map<String, dynamic> values, int seconds);
  FutureOr<int?> increment(String key, [int value = 1]);
  FutureOr<int?> decrement(String key, [int value = 1]);
  FutureOr<bool> forever(String key, dynamic value);
  FutureOr<bool> forget(String key);
  FutureOr<bool> flush();
  String getPrefix();
}

/// Cache repository contract (Illuminate\Contracts\Cache\Repository).
abstract class CacheRepositoryContract {
  FutureOr<bool> has(String key);
  FutureOr<T?> get<T>(String key, [T? defaultValue]);
  FutureOr<T> remember<T>(String key, Duration ttl, FutureOr<T> Function() callback);
  FutureOr<T> rememberForever<T>(String key, FutureOr<T> Function() callback);
  FutureOr<bool> put(String key, dynamic value, [Duration? ttl]);
  FutureOr<bool> add(String key, dynamic value, [Duration? ttl]);
  FutureOr<bool> forever(String key, dynamic value);
  FutureOr<bool> forget(String key);
  FutureOr<bool> clear();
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

/// Authenticatable contract (Illuminate\Contracts\Auth\Authenticatable).
abstract class Authenticatable {
  String getAuthIdentifierName();
  dynamic getAuthIdentifier();
  String getAuthPasswordName();
  String? getAuthPassword();
  String? getRememberToken();
  void setRememberToken(String? value);
  String getRememberTokenName();
}

/// Guard contract (Illuminate\Contracts\Auth\Guard).
abstract class GuardContract {
  FutureOr<bool> check();
  FutureOr<bool> guest();
  FutureOr<Authenticatable?> user();
  FutureOr<dynamic> id();
  FutureOr<bool> validate([Map<String, dynamic> credentials = const {}]);
  FutureOr<bool> hasUser();
  void setUser(Authenticatable user);
}

/// Session handler contract (SessionHandlerInterface).
abstract class SessionHandlerContract {
  FutureOr<bool> open(String savePath, String name);
  FutureOr<bool> close();
  FutureOr<String> read(String sessionId);
  FutureOr<bool> write(String sessionId, String data);
  FutureOr<bool> destroy(String sessionId);
  FutureOr<int> gc(int maxLifetime);
}

/// ShouldQueue marker contract (Illuminate\Contracts\Queue\ShouldQueue).
abstract interface class ShouldQueue {}

/// Queueable job contract.
abstract class QueueJobContract {
  FutureOr<void> handle();
  String get queueName => 'default';
  int get tries => 1;
  int get delaySeconds => 0;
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

/// Middleware contract for HTTP pipeline.
abstract class HttpMiddleware {
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next);
}

/// Exception thrown by HTTP abort() helper.
class HttpException implements Exception {
  final int statusCode;
  final String message;
  final Map<String, String> headers;

  HttpException(this.statusCode, [this.message = '', this.headers = const {}]);

  @override
  String toString() => 'HttpException($statusCode): $message';
}

/// NotFoundHttpException (404).
class NotFoundHttpException extends HttpException {
  NotFoundHttpException([String message = 'Not Found']) : super(404, message);
}

/// AccessDenied / AuthorizationException (403).
class AuthorizationException extends HttpException {
  AuthorizationException([String message = 'This action is unauthorized.'])
      : super(403, message);
}

/// AuthenticationException (401).
class AuthenticationException extends HttpException {
  final String? redirectTo;
  AuthenticationException([
    String message = 'Unauthenticated.',
    this.redirectTo,
  ]) : super(401, message);
}
