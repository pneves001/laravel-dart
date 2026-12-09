part of 'contracts.dart';

/// Middleware contract for HTTP pipeline.
abstract class HttpMiddleware {
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next);
}
