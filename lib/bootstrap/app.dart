import 'dart:io';

import '../app/providers/app_service_provider.dart';
import '../database/migrations/migration_registry.dart';
import '../database/seeders/database_seeder.dart';
import '../laravel_dart.dart';
import '../routes/console.dart';
import '../routes/web.dart';

/// Port of `bootstrap/app.php`.
Application createApplication([String? basePath]) {
  final root = basePath ?? Directory.current.path;

  final app = Application.configure(basePath: root)
      .withProviders([
        AppServiceProvider(),
      ])
      .withRouting(
        web: registerWebRoutes,
        commands: (artisan) {
          // Built-in Artisan commands + routes/console.php closures
        },
        health: '/up',
      )
      .withMiddleware((middleware) {
        // Global middleware configuration
      })
      .withExceptions((exceptions) {
        exceptions.shouldRenderJsonWhen(
          (Request request) => request.isPath('api/*') || request.expectsJson(),
        );
      })
      .create();

  registerBuiltinArtisanCommands(
    app,
    migrationsProvider: appMigrations,
    seederProvider: DatabaseSeeder.new,
  );
  registerUiKitCommands(app);
  registerConsoleRoutes(app.artisan);

  return app;
}
