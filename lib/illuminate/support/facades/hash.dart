import 'helpers.dart';

class Hash {
  Hash._();
  static String make(String value, [Map<String, dynamic> options = const {}]) =>
      app().hash.make(value, options);
  static bool check(String value, String hashedValue) =>
      app().hash.check(value, hashedValue);
  static bool needsRehash(String hashedValue, [Map<String, dynamic> options = const {}]) =>
      app().hash.needsRehash(hashedValue, options);
}
