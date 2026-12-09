/// Exception thrown by [LaravelClient] when the server returns a non-2xx HTTP status.
class LaravelHttpException implements Exception {
  final int statusCode;
  final String message;

  const LaravelHttpException(this.statusCode, this.message);

  @override
  String toString() => 'LaravelHttpException($statusCode): $message';
}

/// Exception thrown on HTTP 422 validation responses with field-level errors.
class LaravelValidationException extends LaravelHttpException {
  final Map<String, List<String>> errors;

  const LaravelValidationException(String message, this.errors)
      : super(422, message);
}
