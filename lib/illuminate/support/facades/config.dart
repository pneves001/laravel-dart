import 'helpers.dart';

class Config {
  Config._();
  static dynamic get(String key, [dynamic defaultValue]) =>
      app().config.getAny(key, defaultValue);
  static void set(String key, dynamic val) => app().config.set(key, val);
  static bool has(String key) => app().config.has(key);
}
