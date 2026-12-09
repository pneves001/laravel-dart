part of 'validation.dart';

/// Exception thrown when validation fails (`Illuminate\Validation\ValidationException`).
class ValidationException implements Exception {
  final Validator validator;
  final int status;
  final String? redirectTo;

  ValidationException(this.validator, {this.status = 422, this.redirectTo});

  Map<String, List<String>> errors() => validator.errors().getMessages();

  String get message =>
      validator.errors().first() ?? 'The given data was invalid.';

  @override
  String toString() => 'ValidationException: $message';
}
