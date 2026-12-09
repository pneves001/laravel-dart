/// Built-in Laravel Artisan commands ported to Dart.
library;

import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../database/database.dart';
import '../encryption/encrypter.dart';
import '../foundation/foundation.dart';
import '../support/support.dart';
import 'console.dart';

part 'commands/inspire_command.dart';
part 'commands/env_command.dart';
part 'commands/key_generate_command.dart';
part 'commands/config_show_command.dart';
part 'commands/route_list_command.dart';
part 'commands/serve_command.dart';
part 'commands/down_command.dart';
part 'commands/up_command.dart';
part 'commands/migrate_commands.dart';
part 'commands/db_seed_command.dart';
part 'commands/make_commands.dart';
part 'commands/reverb_commands.dart';
part 'commands/passport_commands.dart';
part 'commands/telescope_commands.dart';

/// Register standard Artisan commands onto [artisan].
void registerBuiltinArtisanCommands(
  Application app, {
  List<Migration> Function()? migrationsProvider,
  Seeder Function()? seederProvider,
}) {
  final artisan = app.artisan;

  artisan.register(_InspireCommand());
  artisan.register(_EnvCommand(app));
  artisan.register(_KeyGenerateCommand(app));
  artisan.register(_ConfigShowCommand(app));
  artisan.register(_RouteListCommand(app));
  artisan.register(_ServeCommand(app));
  artisan.register(_DownCommand(app));
  artisan.register(_UpCommand(app));
  artisan.register(_MakeModelCommand(app));
  artisan.register(_MakeControllerCommand(app));
  artisan.register(_MakeMigrationCommand(app));
  artisan.register(_MakeCommandCommand(app));
  artisan.register(_ReverbStartCommand(app));
  artisan.register(_ReverbInstallCommand(app));
  artisan.register(_PassportClientCommand(app));
  artisan.register(_TelescopeClearCommand(app));
  artisan.register(_TelescopePruneCommand(app));

  if (migrationsProvider != null) {
    artisan.register(_MigrateCommand(app, migrationsProvider));
    artisan.register(_MigrateRollbackCommand(app, migrationsProvider));
    artisan.register(_MigrateFreshCommand(app, migrationsProvider));
    artisan.register(_MigrateStatusCommand(app, migrationsProvider));
  }
  if (seederProvider != null) {
    artisan.register(_DbSeedCommand(app, seederProvider));
  }
}
