part of 'foundation.dart';

/// HTTP Kernel (`Illuminate\Foundation\Http\Kernel`).
class HttpKernel {
  final Application app;
  final List<dynamic> globalMiddleware = [];

  HttpKernel(this.app);

  Future<Response> handle(Request request) async {
    try {
      // Maintenance mode check
      if (app.isDownForMaintenance() && request.path != 'up') {
        return Response('Service Unavailable', 503);
      }

      if (globalMiddleware.isEmpty) {
        return await app.router.dispatch(request);
      }

      return await _runThroughGlobalMiddleware(request);
    } catch (e, st) {
      return _handleException(request, e, st);
    }
  }

  Future<Response> _runThroughGlobalMiddleware(Request request) async {
    Future<Response> run(int idx, Request req) async {
      if (idx >= globalMiddleware.length) {
        return await app.router.dispatch(req);
      }
      final mw = globalMiddleware[idx];
      dynamic res;
      if (mw is HttpMiddleware) {
        res = await mw.handle(req, (nextReq) => run(idx + 1, nextReq as Request));
      } else if (mw is Function) {
        res = await mw(req, (nextReq) => run(idx + 1, nextReq as Request));
      } else {
        res = await run(idx + 1, req);
      }
      return Router.toResponse(req, res);
    }

    return run(0, request);
  }

  Response _handleException(Request request, Object error, StackTrace stack) {
    app.exceptionsConfig.report(error, stack);
    app.log.error(error.toString(), {'path': request.path});

    final wantsJson = app.exceptionsConfig.jsonWhen?.call(request) ??
        request.expectsJson();

    if (error is ValidationException) {
      if (wantsJson) {
        return JsonResponse(
          {
            'message': error.message,
            'errors': error.errors(),
          },
          error.status,
        );
      }
      return Response(error.message, error.status);
    }

    if (error is HttpException) {
      if (wantsJson) {
        return JsonResponse({'message': error.message}, error.statusCode, error.headers);
      }
      return Response(error.message, error.statusCode, error.headers);
    }

    if (wantsJson) {
      return JsonResponse(
        {
          'message': app.isDebug ? error.toString() : 'Server Error',
        },
        500,
      );
    }
    return Response(
      app.isDebug ? '500 Server Error: $error' : 'Server Error',
      500,
    );
  }

  /// Convert this HttpKernel into a Shelf handler for real TCP HTTP serving.
  shelf.Handler toShelfHandler() {
    final trustProxies = app.config.get<bool>('app.trust_proxies') ?? false;
    return (shelf.Request shelfReq) async {
      final laravelReq = await Request.fromShelf(
        shelfReq,
        trustProxies: trustProxies,
      );
      final laravelResp = await handle(laravelReq);
      return laravelResp.toShelf();
    };
  }
}
