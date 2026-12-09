part of 'contracts.dart';

/// Exception thrown when a container binding cannot be resolved.
class BindingResolutionException implements Exception {
  final String message;
  BindingResolutionException(this.message);

  @override
  String toString() => 'BindingResolutionException: $message';
}

/// Exception thrown when an entry is not found in the container.
class EntryNotFoundException implements Exception {
  final String id;
  EntryNotFoundException(this.id);

  @override
  String toString() => 'EntryNotFoundException: Target [$id] is not bound.';
}

/// Exception thrown by HTTP abort() helper.
class HttpException implements Exception {
  final int statusCode;
  final String message;
  final Map<String, String> headers;

  HttpException(this.statusCode, [this.message = '', this.headers = const {}]);

  @override
  String toString() => 'HttpException($statusCode): $message';
}

/// NotFoundHttpException (404).
class NotFoundHttpException extends HttpException {
  NotFoundHttpException([String message = 'Not Found']) : super(404, message);
}

/// AccessDenied / AuthorizationException (403).
class AuthorizationException extends HttpException {
  AuthorizationException([String message = 'This action is unauthorized.'])
      : super(403, message);
}

/// AuthenticationException (401).
class AuthenticationException extends HttpException {
  final String? redirectTo;
  AuthenticationException([
    String message = 'Unauthenticated.',
    this.redirectTo,
  ]) : super(401, message);
}
