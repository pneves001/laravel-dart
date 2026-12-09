part of 'hashing.dart';

/// HashManager matching `Illuminate\Hashing\HashManager`.
class HashManager implements HasherContract {
  final Map<String, HasherContract> _drivers = {};
  String _defaultDriver;

  HashManager({String defaultDriver = 'pbkdf2', int rounds = 100000})
      : _defaultDriver = defaultDriver {
    final pbkdf2 = Pbkdf2Hasher(defaultRounds: rounds);
    _drivers['pbkdf2'] = pbkdf2;
    _drivers['bcrypt'] = pbkdf2;
  }

  void extend(String driver, HasherContract hasher) => _drivers[driver] = hasher;

  void setDefaultDriver(String driver) => _defaultDriver = driver;

  HasherContract driver([String? name]) {
    final key = name ?? _defaultDriver;
    return _drivers[key] ?? (throw StateError('Hash driver [$key] not supported.'));
  }

  @override
  String make(String value, [Map<String, dynamic> options = const {}]) =>
      driver().make(value, options);

  @override
  bool check(String value, String hashedValue, [Map<String, dynamic> options = const {}]) =>
      driver().check(value, hashedValue, options);

  @override
  bool needsRehash(String hashedValue, [Map<String, dynamic> options = const {}]) =>
      driver().needsRehash(hashedValue, options);

  @override
  Map<String, dynamic> info(String hashedValue) => driver().info(hashedValue);
}
