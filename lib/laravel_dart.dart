/// Laravel Dart Framework & Facades barrel library.
/// Exports all 38 Illuminate modules, Laravel global helpers, and Facades.
library;

export 'illuminate/auth/auth.dart';
export 'illuminate/broadcasting/broadcasting.dart';
export 'illuminate/bus/bus.dart';
export 'illuminate/cache/cache.dart';
export 'illuminate/collections/collection.dart';
export 'illuminate/concurrency/concurrency.dart';
export 'illuminate/conditionable/conditionable.dart';
export 'illuminate/config/repository.dart';
export 'illuminate/console/builtin_commands.dart';
export 'illuminate/console/console.dart';
export 'illuminate/container/container.dart';
export 'illuminate/contracts/contracts.dart';
export 'illuminate/cookie/cookie.dart';
export 'illuminate/database/database.dart';
export 'illuminate/encryption/encrypter.dart';
export 'illuminate/events/dispatcher.dart';
export 'illuminate/filesystem/filesystem.dart';
export 'illuminate/foundation/foundation.dart';
export 'illuminate/hashing/hashing.dart';
export 'illuminate/http/http.dart';
export 'illuminate/image/image.dart';
export 'illuminate/json_schema/json_schema.dart';
export 'illuminate/log/log.dart';
export 'illuminate/macroable/macroable.dart';
export 'illuminate/mail/mail.dart';
export 'illuminate/notifications/notifications.dart';
export 'illuminate/pagination/pagination.dart';
export 'illuminate/pipeline/pipeline.dart';
export 'illuminate/process/process.dart';
export 'illuminate/queue/queue.dart';
export 'illuminate/redis/redis.dart';
export 'illuminate/reflection/reflection.dart';
export 'illuminate/routing/routing.dart';
export 'illuminate/session/session.dart';
export 'illuminate/support/support.dart';
export 'illuminate/testing/testing.dart';
export 'illuminate/translation/translation.dart';
export 'illuminate/validation/validation.dart';
export 'cashier/cashier.dart';
export 'illuminate/view/view.dart';
export 'passport/passport.dart';
export 'reverb/reverb.dart';
export 'scout/scout.dart';
export 'socialite/socialite.dart';
export 'telescope/telescope.dart';
export 'ui_kits/ui_kits.dart';

import 'illuminate/cache/cache.dart';
import 'illuminate/console/console.dart';
import 'illuminate/contracts/contracts.dart';
import 'illuminate/database/database.dart';
import 'illuminate/encryption/encrypter.dart';
import 'illuminate/filesystem/filesystem.dart';
import 'illuminate/foundation/foundation.dart';
import 'illuminate/http/http.dart';
import 'illuminate/log/log.dart';
import 'illuminate/mail/mail.dart';
import 'illuminate/notifications/notifications.dart';
import 'illuminate/process/process.dart';
import 'illuminate/redis/redis.dart';
import 'illuminate/routing/routing.dart';
import 'illuminate/session/session.dart';
import 'illuminate/support/support.dart';
import 'illuminate/testing/testing.dart';
import 'illuminate/validation/validation.dart';
import 'illuminate/view/view.dart';

// ---------------------------------------------------------------------------
// Global Laravel Helper Functions
// ---------------------------------------------------------------------------

Application app() => Facade.resolve<Application>(Application);

dynamic config(String key, [dynamic defaultValue]) =>
    app().config.getAny(key, defaultValue);

dynamic env(String key, [dynamic defaultValue]) => Env.get(key, defaultValue);

View view(String name, [Map<String, dynamic> data = const {}]) =>
    app().view.make(name, data);

ResponseFactory response() => app().responseFactory;

Redirector redirect() => app().redirect;

String route(String name, [Map<String, dynamic> parameters = const {}, bool absolute = true]) =>
    app().url.route(name, parameters, absolute);

String url(String path, [Map<String, dynamic> query = const {}]) =>
    app().url.to(path, query);

String bcrypt(String value, [Map<String, dynamic> options = const {}]) =>
    app().hash.make(value, options);

DateTime now() => DateTime.now();

Faker fake([int? seed]) => Faker(seed);

String trans(String key, {Map<String, dynamic> replace = const {}, String? locale}) =>
    app().translator.get(key, replace: replace, locale: locale);

Never abort(int code, [String message = '']) => throw HttpException(code, message);

void abortIf(bool condition, int code, [String message = '']) {
  if (condition) abort(code, message);
}

void abortUnless(bool condition, int code, [String message = '']) {
  if (!condition) abort(code, message);
}

// ---------------------------------------------------------------------------
// Static Facades (`Illuminate\Support\Facades\*`)
// ---------------------------------------------------------------------------

class RouteFacade {
  RouteFacade._();
  static Router get _r => app().router;
  static Route get(String uri, RouteAction action) => _r.get(uri, action);
  static Route post(String uri, RouteAction action) => _r.post(uri, action);
  static Route put(String uri, RouteAction action) => _r.put(uri, action);
  static Route patch(String uri, RouteAction action) => _r.patch(uri, action);
  static Route delete(String uri, RouteAction action) => _r.delete(uri, action);
  static Route view(String uri, String viewName, [Map<String, dynamic> data = const {}]) =>
      _r.view(uri, viewName, data);
  static Route redirect(String uri, String destination, [int status = 302]) =>
      _r.redirect(uri, destination, status);
  static RouteRegistrar prefix(String p) => _r.prefix(p);
  static RouteRegistrar middleware(Object mw) => _r.middleware(mw);
  static bool has(String name) => _r.has(name);
}

class DB {
  DB._();
  static DatabaseConnection connection([String? name]) => app().db.connection(name);
  static QueryBuilder table(String tableName, [String? connectionName]) =>
      app().db.table(tableName, connectionName);
  static List<Map<String, dynamic>> select(String sql, [List<Object?> bindings = const []]) =>
      connection().select(sql, bindings);
  static T transaction<T>(T Function() action) => connection().transaction(action);
  static SqlExpression raw(String sql) => SqlExpression(sql);
}

class Schema {
  Schema._();
  static SchemaBuilder get _s => DB.connection().schema;
  static void create(String table, void Function(Blueprint table) cb) => _s.create(table, cb);
  static void dropIfExists(String table) => _s.dropIfExists(table);
  static bool hasTable(String table) => _s.hasTable(table);
  static bool hasColumn(String table, String column) => _s.hasColumn(table, column);
}

class Cache {
  Cache._();
  static CacheRepository store([String? name]) => app().cache.store(name);
  static Future<T?> get<T>(String key, [T? defaultValue]) async =>
      await app().cache.get<T>(key, defaultValue);
  static Future<bool> put(String key, dynamic value, [Duration? ttl]) async =>
      await app().cache.put(key, value, ttl);
  static Future<bool> has(String key) async => await app().cache.has(key);
  static Future<bool> forget(String key) async => await app().cache.forget(key);
  static CacheLock lock(String name, [int seconds = 0, String? owner]) =>
      app().cache.lock(name, seconds, owner);
}

class Config {
  Config._();
  static dynamic get(String key, [dynamic defaultValue]) =>
      app().config.getAny(key, defaultValue);
  static void set(String key, dynamic val) => app().config.set(key, val);
  static bool has(String key) => app().config.has(key);
}

class Log {
  Log._();
  static Logger channel([String? name]) => app().log.channel(name);
  static void info(String msg, [Map<String, dynamic> ctx = const {}]) =>
      app().log.info(msg, ctx);
  static void error(String msg, [Map<String, dynamic> ctx = const {}]) =>
      app().log.error(msg, ctx);
  static void warning(String msg, [Map<String, dynamic> ctx = const {}]) =>
      app().log.warning(msg, ctx);
  static void debug(String msg, [Map<String, dynamic> ctx = const {}]) =>
      app().log.debug(msg, ctx);
}

class Hash {
  Hash._();
  static String make(String value, [Map<String, dynamic> options = const {}]) =>
      app().hash.make(value, options);
  static bool check(String value, String hashedValue) =>
      app().hash.check(value, hashedValue);
  static bool needsRehash(String hashedValue, [Map<String, dynamic> options = const {}]) =>
      app().hash.needsRehash(hashedValue, options);
}

class Crypt {
  Crypt._();
  static Encrypter get _e =>
      app().encrypter ?? (throw StateError('APP_KEY is not configured.'));
  static String encrypt(dynamic value, [bool serialize = true]) =>
      _e.encrypt(value, serialize);
  static String encryptString(String value) => _e.encryptString(value);
  static dynamic decrypt(String payload, [bool unserialize = true]) =>
      _e.decrypt(payload, unserialize);
  static String decryptString(String payload) => _e.decryptString(payload);
}

class Session {
  Session._();
  static SessionManager get manager => app().session;
}

class Auth {
  Auth._();
  static GuardContract guard([String? name]) => app().auth.guard(name);
}

class GateFacade {
  GateFacade._();
}

class Event {
  Event._();
  static void listen(Object events, Function listener) => app().events.listen(events, listener);
  static List<dynamic> dispatch(Object event, [dynamic payload, bool halt = false]) =>
      app().events.dispatch(event, payload, halt);
}

class Bus {
  Bus._();
  static Future<dynamic> dispatch(Object command) => app().bus.dispatch(command);
  static Future<dynamic> dispatchSync(Object command) => app().bus.dispatchSync(command);
}

class Queue {
  Queue._();
  static Future<int?> push(String jobName, [Map<String, dynamic> data = const {}, String? queue]) =>
      app().queue.push(jobName, data, queue);
  static void fake() => app().queue.fake();
}

class Mail {
  Mail._();
  static PendingMail to(Object users) => app().mail.to(users);
  static ArrayMailTransport fake() => app().mail.fake();
}

class NotificationFacade {
  NotificationFacade._();
  static Future<void> send(Object notifiable, Notification notification) =>
      app().notifications.send(notifiable, notification);
  static void fake() => app().notifications.fake();
}

class Storage {
  Storage._();
  static FilesystemDisk disk([String? name]) => app().storage.disk(name);
  static FilesystemDisk fake([String disk = 'local']) => app().storage.fake(disk);
}

class Artisan {
  Artisan._();
  static Future<int> call(String commandLine, {CommandOutput? output}) =>
      app().artisan.call(commandLine, output: output);
  static ClosureCommand command(
    String signature,
    Function(ClosureCommand cmd) callback,
  ) =>
      app().artisan.command(signature, callback);
}

class Http {
  Http._();
  static Future<HttpClientResponse> get(String url) => app().httpClient.get(url);
  static Future<HttpClientResponse> post(String url, [Map<String, dynamic>? data]) =>
      app().httpClient.post(url, data);
  static void fake(Map<String, HttpClientResponse> stubs) => app().httpClient.fake(stubs);
}

class ProcessFacade {
  ProcessFacade._();
  static Future<ProcessResult> run(String executable, [List<String> args = const []]) =>
      app().process.run(executable, args);
  static void fake(Map<String, ProcessResult> stubs) => app().process.fake(stubs);
}

class Concurrency {
  Concurrency._();
  static Future<List<T>> run<T>(List<Future<T> Function()> tasks, [String? driver]) =>
      app().concurrency.run<T>(tasks, driver);
}

class Redis {
  Redis._();
  static RedisConnection connection([String name = 'default']) =>
      app().redis.connection(name);
}

class ValidatorFacade {
  ValidatorFacade._();
  static Validator make(Map<String, dynamic> data, Map<String, dynamic> rules,
          {Map<String, String> messages = const {}}) =>
      app().validation.make(data, rules, messages: messages);
}
