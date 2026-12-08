/// Illuminate\Session ported to Dart.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../contracts/contracts.dart';
import '../cookie/cookie.dart';
import '../http/http.dart';
import '../support/support.dart';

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

/// File-backed session handler (`file` driver).
class FileSessionHandler implements SessionHandlerContract {
  final String directory;
  static final RegExp _validId = RegExp(r'^[A-Za-z0-9]{40}$');

  FileSessionHandler(this.directory);

  String _sessionPath(String sessionId) {
    if (!_validId.hasMatch(sessionId)) {
      throw ArgumentError('Invalid session ID.');
    }
    return p.join(directory, sessionId);
  }

  @override
  bool open(String savePath, String name) => true;

  @override
  bool close() => true;

  @override
  String read(String sessionId) {
    if (!_validId.hasMatch(sessionId)) return '';
    final file = File(_sessionPath(sessionId));
    if (!file.existsSync()) return '';
    return file.readAsStringSync();
  }

  @override
  bool write(String sessionId, String data) {
    final file = File(_sessionPath(sessionId));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(data);
    return true;
  }

  @override
  bool destroy(String sessionId) {
    if (!_validId.hasMatch(sessionId)) return false;
    final file = File(_sessionPath(sessionId));
    if (file.existsSync()) file.deleteSync();
    return true;
  }

  @override
  int gc(int maxLifetime) {
    final dir = Directory(directory);
    if (!dir.existsSync()) return 0;
    final cutoff = DateTime.now().subtract(Duration(seconds: maxLifetime));
    var deleted = 0;
    for (final entity in dir.listSync().whereType<File>()) {
      if (entity.lastModifiedSync().isBefore(cutoff)) {
        entity.deleteSync();
        deleted++;
      }
    }
    return deleted;
  }
}

/// Session Store matching `Illuminate\Session\Store`.
class SessionStore {
  final String name;
  final SessionHandlerContract handler;
  String _id;
  Map<String, dynamic> _attributes = {};
  bool _started = false;

  SessionStore(this.name, this.handler, [String? id])
      : _id = (id != null && FileSessionHandler._validId.hasMatch(id))
            ? id
            : Str.random(40);

  String getId() => _id;

  void setId(String id) {
    _id = FileSessionHandler._validId.hasMatch(id) ? id : Str.random(40);
  }

  bool isStarted() => _started;

  Future<bool> start() async {
    final raw = await handler.read(_id);
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _attributes = decoded;
        }
      } catch (_) {
        _attributes = {};
      }
    }
    if (!_attributes.containsKey('_token')) {
      regenerateToken();
    }
    _started = true;
    return true;
  }

  Future<void> save() async {
    _ageFlashData();
    await handler.write(_id, jsonEncode(_attributes));
    _started = false;
  }

  bool has(String key) => Arr.has(_attributes, key) && get(key) != null;

  dynamic get(String key, [dynamic defaultValue]) =>
      Arr.get(_attributes, key, defaultValue);

  void put(String key, dynamic val) => Arr.set(_attributes, key, val);

  void push(String key, dynamic val) {
    final current = get(key);
    final list = current is List ? List<dynamic>.from(current) : <dynamic>[];
    list.add(val);
    put(key, list);
  }

  dynamic pull(String key, [dynamic defaultValue]) {
    final val = get(key, defaultValue);
    forget(key);
    return val;
  }

  void flash(String key, dynamic val) {
    put(key, val);
    push('_flash.new', key);
  }

  void _ageFlashData() {
    final oldKeys = (get('_flash.old') as List?)?.cast<String>() ?? const <String>[];
    for (final key in oldKeys) {
      forget(key);
    }
    put('_flash.old', get('_flash.new', <String>[]));
    put('_flash.new', <String>[]);
  }

  void forget(String key) => Arr.forget(_attributes, key);

  void flush() => _attributes.clear();

  Map<String, dynamic> all() => Map<String, dynamic>.from(_attributes);

  String token() {
    if (!has('_token')) {
      regenerateToken();
    }
    return get('_token') as String;
  }

  void regenerateToken() => put('_token', Str.random(40));

  Future<bool> regenerate([bool destroy = false]) async {
    if (destroy) {
      await handler.destroy(_id);
    }
    _id = Str.random(40);
    return true;
  }

  Future<bool> invalidate() async {
    flush();
    return regenerate(true);
  }
}

/// Session Manager (`Illuminate\Session\SessionManager`).
class SessionManager {
  final Map<String, SessionHandlerContract> _handlers = {};
  String _defaultDriver;
  final String cookieName;

  SessionManager({
    String defaultDriver = 'array',
    this.cookieName = 'laravel_session',
    Map<String, SessionHandlerContract>? handlers,
  }) : _defaultDriver = defaultDriver {
    _handlers['array'] = ArraySessionHandler();
    if (handlers != null) _handlers.addAll(handlers);
  }

  void addHandler(String driver, SessionHandlerContract handler) =>
      _handlers[driver] = handler;

  void setDefaultDriver(String driver) => _defaultDriver = driver;

  SessionStore driver([String? name]) {
    final key = name ?? _defaultDriver;
    final handler = _handlers[key] ?? _handlers['array']!;
    return SessionStore(cookieName, handler);
  }
}

/// Middleware that starts and saves the session around each request.
class StartSession implements HttpMiddleware {
  final SessionManager manager;
  final bool secure;
  final String sameSite;

  StartSession(this.manager, {this.secure = false, this.sameSite = 'lax'});

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) async {
    if (request is! Request) return next(request);

    final store = manager.driver();
    final existingId = request.cookie(store.name);
    if (existingId != null && existingId.isNotEmpty) {
      store.setId(existingId);
    }
    await store.start();
    request.session = store;

    final response = await next(request);
    await store.save();

    if (response is Response) {
      response.withCookie(Cookie(
        store.name,
        store.getId(),
        minutes: 120,
        secure: secure,
        httpOnly: true,
        sameSite: sameSite,
      ));
    }
    return response;
  }
}

/// Middleware that verifies CSRF tokens on state-changing requests.
class VerifyCsrfToken implements HttpMiddleware {
  final Set<String> except;
  VerifyCsrfToken({this.except = const {}});

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) {
    if (request is! Request) return next(request);
    const readingMethods = {'GET', 'HEAD', 'OPTIONS'};
    if (readingMethods.contains(request.method)) {
      return next(request);
    }
    if (except.any((p) => request.isPath(p))) {
      return next(request);
    }

    final session = request.session;
    if (session is! SessionStore) {
      throw HttpException(419, 'CSRF session unavailable.');
    }
    final sessionToken = session.token();
    final reqToken =
        request.input('_token')?.toString() ?? request.header('x-csrf-token');
    if (reqToken == null || !_constantTimeEquals(reqToken, sessionToken)) {
      throw HttpException(419, 'CSRF token mismatch.');
    }
    return next(request);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
