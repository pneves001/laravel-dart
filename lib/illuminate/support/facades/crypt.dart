import '../../encryption/encrypter.dart';
import 'helpers.dart';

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
