part of '../telescope.dart';

/// HTTP Middleware recording incoming requests into Telescope.
class TelescopeMiddleware implements HttpMiddleware {
  final TelescopeManager telescope;
  TelescopeMiddleware(this.telescope);

  @override
  Future<dynamic> handle(
    dynamic request,
    FutureOr<dynamic> Function(dynamic request) next,
  ) async {
    if (request is! Request) return next(request);
    if (request.path.startsWith('telescope')) {
      return next(request);
    }

    telescope.startNewBatch();
    final sw = Stopwatch()..start();
    try {
      final response = await next(request);
      sw.stop();
      if (response is Response) {
        await telescope.recordRequest(request, response, sw.elapsedMilliseconds);
      }
      return response;
    } catch (e, st) {
      sw.stop();
      await telescope.recordException(e, st);
      rethrow;
    }
  }
}
