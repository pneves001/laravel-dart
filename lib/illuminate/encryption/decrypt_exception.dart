part of 'encrypter.dart';

class EncryptException implements Exception {
  final String message;
  EncryptException(this.message);
  @override
  String toString() => 'EncryptException: $message';
}

class DecryptException implements Exception {
  final String message;
  DecryptException(this.message);
  @override
  String toString() => 'DecryptException: $message';
}
