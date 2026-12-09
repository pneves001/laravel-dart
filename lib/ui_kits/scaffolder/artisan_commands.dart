import '../../illuminate/console/console.dart';
import '../../illuminate/foundation/foundation.dart';
import '../kits/ui_kit_kind.dart';
import 'ui_kit_scaffolder.dart';

/// Register UI Kit Artisan CLI commands (`ui:install`, `breeze:install`, `jetstream:install`, `flutter:install`, `ui`).
void registerUiKitCommands(Application app) {
  app.artisan.register(_UiInstallCommand(app));
  app.artisan.register(_BreezeInstallCommand(app));
  app.artisan.register(_JetstreamInstallCommand(app));
  app.artisan.register(_FlutterInstallCommand(app));
  app.artisan.register(_LegacyUiCommand(app));
}

class _UiInstallCommand extends Command {
  final Application application;
  _UiInstallCommand(this.application);

  @override
  String get signature =>
      'ui:install {kit?} {--teams} {--api} {--workos} {--force}';
  @override
  String get description =>
      'Install any Laravel Starter Kit, Breeze, Jetstream, or laravel/ui preset';

  @override
  int handle() {
    final raw = argument('kit') ?? 'starter:react';
    final kind = UiKitKind.parse(raw);
    final written = UiKitScaffolder(application).install(
      kind,
      teams: option('teams') == true,
      api: option('api') == true,
      workos: option('workos') == true,
      force: option('force') == true,
    );
    info('Installed [${kind.id}] (${kind.label}) — ${written.length} file(s) written.');
    return 0;
  }
}

class _BreezeInstallCommand extends Command {
  final Application application;
  _BreezeInstallCommand(this.application);

  @override
  String get signature => 'breeze:install {stack?} {--force}';
  @override
  String get description => 'Install Laravel Breeze scaffolding (blade, livewire, react, vue, api)';

  @override
  int handle() {
    final stack = (argument('stack') ?? 'blade').toLowerCase();
    final kind = UiKitKind.parse('breeze:$stack');
    final written = UiKitScaffolder(application).install(
      kind,
      force: option('force') == true,
    );
    info('Breeze [${kind.id}] installed (${written.length} file(s) written).');
    return 0;
  }
}

class _JetstreamInstallCommand extends Command {
  final Application application;
  _JetstreamInstallCommand(this.application);

  @override
  String get signature => 'jetstream:install {stack?} {--teams} {--api} {--force}';
  @override
  String get description => 'Install Laravel Jetstream scaffolding (livewire, inertia)';

  @override
  int handle() {
    final stack = (argument('stack') ?? 'livewire').toLowerCase();
    final kind = UiKitKind.parse('jetstream:$stack');
    final written = UiKitScaffolder(application).install(
      kind,
      teams: option('teams') == true,
      api: option('api') == true,
      force: option('force') == true,
    );
    info('Jetstream [${kind.id}] installed (${written.length} file(s) written).');
    return 0;
  }
}

class _FlutterInstallCommand extends Command {
  final Application application;
  _FlutterInstallCommand(this.application);

  @override
  String get signature => 'flutter:install {--teams} {--force}';
  @override
  String get description =>
      'Install Flutter end-to-end UI Kit app scaffolding connected to Laravel Dart';

  @override
  int handle() {
    final written = UiKitScaffolder(application).install(
      UiKitKind.flutter,
      teams: option('teams') == true,
      force: option('force') == true,
    );
    info('Flutter UI Kit installed (${written.length} file(s) written).');
    return 0;
  }
}

class _LegacyUiCommand extends Command {
  final Application application;
  _LegacyUiCommand(this.application);

  @override
  String get signature => 'ui {type?} {--auth} {--force}';
  @override
  String get description => 'Swap the front-end scaffolding (laravel/ui: bootstrap, vue, react)';

  @override
  int handle() {
    final type = (argument('type') ?? 'bootstrap').toLowerCase();
    final kind = UiKitKind.parse('ui:$type');
    final written = UiKitScaffolder(application).install(
      kind,
      force: option('force') == true,
    );
    info('Laravel UI [${kind.id}] installed (${written.length} file(s) written).');
    return 0;
  }
}
