part of 'foundation.dart';

/// Fluent Application Builder (`Application::configure(basePath)->withRouting(...)->create()`).
class ApplicationBuilder {
  final Application app;
  final MiddlewareConfig _middlewareConfig = MiddlewareConfig();
  final ExceptionsConfig _exceptionsConfig = ExceptionsConfig();

  ApplicationBuilder(this.app);

  ApplicationBuilder withRouting({
    void Function(Router router)? web,
    void Function(Router router)? api,
    String apiPrefix = 'api',
    void Function(ConsoleApplication artisan)? commands,
    String? health,
  }) {
    if (health != null) {
      app.router.get(health, (req) {
        return Response(
          '<!DOCTYPE html><html><body style="font-family:sans-serif;padding:2rem;">'
          '<h1>Application up</h1><p>Status: OK</p></body></html>',
          200,
        );
      }).name('health');
    }

    if (web != null) {
      app.router.middleware('web').group(() => web(app.router));
    }
    if (api != null) {
      app.router.prefix(apiPrefix).middleware('api').group(() => api(app.router));
    }
    if (commands != null) {
      commands(app.artisan);
    }
    return this;
  }

  ApplicationBuilder withMiddleware(void Function(MiddlewareConfig middleware) callback) {
    callback(_middlewareConfig);
    _middlewareConfig.aliases.forEach(app.router.aliasMiddleware);
    app.httpKernel.globalMiddleware.addAll(_middlewareConfig.globalMiddleware);
    return this;
  }

  ApplicationBuilder withExceptions(void Function(ExceptionsConfig exceptions) callback) {
    callback(_exceptionsConfig);
    app.exceptionsConfig = _exceptionsConfig;
    return this;
  }

  ApplicationBuilder withProviders(List<ServiceProvider> providers) {
    for (final p in providers) {
      app.register(p);
    }
    return this;
  }

  Application create() {
    app.boot();
    return app;
  }
}
