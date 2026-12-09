part of 'session.dart';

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
