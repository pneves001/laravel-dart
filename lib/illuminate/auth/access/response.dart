part of '../auth.dart';

/// Authorization response (`Illuminate\Auth\Access\Response`).
class AccessResponse {
  final bool allowed;
  final String? message;
  final String? code;

  const AccessResponse({required this.allowed, this.message, this.code});

  factory AccessResponse.allow([String? message, String? code]) =>
      AccessResponse(allowed: true, message: message, code: code);

  factory AccessResponse.deny([String? message, String? code]) =>
      AccessResponse(allowed: false, message: message, code: code);

  bool get denied => !allowed;

  void authorize() {
    if (denied) {
      throw AuthorizationException(message ?? 'This action is unauthorized.');
    }
  }
}
