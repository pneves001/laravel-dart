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

class _InspireCommand extends Command {
  @override
  String get signature => 'inspire';
  @override
  String get description => 'Display an inspiring quote';
  @override
  int handle() {
    comment(Inspiring.quote());
    return 0;
  }
}

class _EnvCommand extends Command {
  final Application application;
  _EnvCommand(this.application);
  @override
  String get signature => 'env';
  @override
  String get description => 'Display the current framework environment';
  @override
  int handle() {
    info('The application environment is [${application.environment()}].');
    return 0;
  }
}

class _KeyGenerateCommand extends Command {
  final Application application;
  _KeyGenerateCommand(this.application);
  @override
  String get signature => 'key:generate {--show}';
  @override
  String get description => 'Set the application key';
  @override
  int handle() {
    final key = Encrypter.generateAppKey();
    if (option('show') == true) {
      comment(key);
      return 0;
    }
    final envFile = File(application.path('.env'));
    if (!envFile.existsSync()) {
      final example = File(application.path('.env.example'));
      if (example.existsSync()) {
        example.copySync(envFile.path);
      } else {
        envFile.writeAsStringSync('APP_KEY=\n');
      }
    }
    var content = envFile.readAsStringSync();
    if (RegExp(r'^APP_KEY=.*$', multiLine: true).hasMatch(content)) {
      content = content.replaceFirst(
          RegExp(r'^APP_KEY=.*$', multiLine: true), 'APP_KEY=$key');
    } else {
      content = '$content\nAPP_KEY=$key\n';
    }
    envFile.writeAsStringSync(content);
    application.config.set('app.key', key);
    application.encrypter = Encrypter.fromAppKey(key);
    info('Application key set successfully.');
    return 0;
  }
}

class _ConfigShowCommand extends Command {
  final Application application;
  _ConfigShowCommand(this.application);
  @override
  String get signature => 'config:show {key?}';
  @override
  String get description => 'Display all of the values for a given configuration file or key';
  @override
  int handle() {
    final key = argument('key');
    if (key == null || key.isEmpty) {
      line(application.config.all().toString());
    } else {
      line('${application.config.getAny(key)}');
    }
    return 0;
  }
}

class _RouteListCommand extends Command {
  final Application application;
  _RouteListCommand(this.application);
  @override
  String get signature => 'route:list';
  @override
  String get description => 'List all registered routes';
  @override
  int handle() {
    final routes = application.router.routes.getRoutes();
    if (routes.isEmpty) {
      info("Your application doesn't have any routes.");
      return 0;
    }
    for (final r in routes) {
      final methods = r.methods.join('|').padRight(10);
      final name = r.routeName ?? '';
      line('  $methods ${r.uri.padRight(30)} $name');
    }
    return 0;
  }
}

class _ServeCommand extends Command {
  final Application application;
  _ServeCommand(this.application);
  @override
  String get signature => 'serve {--host=} {--port=} {--tries=}';
  @override
  String get description => 'Serve the application on the Dart HTTP server';

  @override
  Future<int> handle() async {
    final host = (option('host') as String?) ??
        Env.getString('SERVER_HOST', '127.0.0.1');
    final explicitPortStr = option('port') as String?;
    final hasExplicitPort =
        explicitPortStr != null && explicitPortStr.isNotEmpty;
    final basePort = hasExplicitPort
        ? (int.tryParse(explicitPortStr) ?? 8000)
        : Env.getInt('SERVER_PORT', 8000);
    final tries =
        int.tryParse((option('tries') as String?) ?? '') ?? 10;

    final maxAttempts = hasExplicitPort ? 1 : (tries < 1 ? 1 : tries + 1);
    HttpServer? server;

    for (var offset = 0; offset < maxAttempts; offset++) {
      final candidatePort = basePort + offset;
      try {
        server = await application.serve(host: host, port: candidatePort);
        break;
      } on SocketException catch (e) {
        final isLastAttempt = offset + 1 >= maxAttempts;
        if (isLastAttempt) {
          error(
              'Failed to listen on $host:$candidatePort (${e.osError?.message ?? e.message}).');
          return 1;
        }
        warn('Port $candidatePort is already in use, trying ${candidatePort + 1}...');
      }
    }

    if (server == null) return 1;

    info('Server running on [http://${server.address.host}:${server.port}].');
    info('Press Ctrl+C to stop the server.');
    await ProcessSignal.sigint.watch().first;
    await server.close();
    return 0;
  }
}

class _DownCommand extends Command {
  final Application application;
  _DownCommand(this.application);
  @override
  String get signature => 'down';
  @override
  String get description => 'Put the application into maintenance mode';
  @override
  int handle() {
    final file = File(application.storagePath('framework/down'));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('{"time":${DateTime.now().millisecondsSinceEpoch}}');
    info('Application is now in maintenance mode.');
    return 0;
  }
}

class _UpCommand extends Command {
  final Application application;
  _UpCommand(this.application);
  @override
  String get signature => 'up';
  @override
  String get description => 'Bring the application out of maintenance mode';
  @override
  int handle() {
    final file = File(application.storagePath('framework/down'));
    if (file.existsSync()) file.deleteSync();
    info('Application is now live.');
    return 0;
  }
}

class _MigrateCommand extends Command {
  final Application application;
  final List<Migration> Function() provider;
  _MigrateCommand(this.application, this.provider);

  @override
  String get signature => 'migrate';
  @override
  String get description => 'Run the database migrations';

  @override
  Future<int> handle() async {
    final migrator = Migrator(application.db.connection(), provider());
    final ran = await migrator.run();
    if (ran.isEmpty) {
      info('Nothing to migrate.');
    } else {
      for (final name in ran) {
        info('Migrated: $name');
      }
    }
    return 0;
  }
}

class _MigrateRollbackCommand extends Command {
  final Application application;
  final List<Migration> Function() provider;
  _MigrateRollbackCommand(this.application, this.provider);

  @override
  String get signature => 'migrate:rollback {--step=}';
  @override
  String get description => 'Rollback the last database migration';

  @override
  Future<int> handle() async {
    final steps = int.tryParse((option('step') as String?) ?? '') ?? 1;
    final migrator = Migrator(application.db.connection(), provider());
    final rolled = await migrator.rollback(steps: steps);
    if (rolled.isEmpty) {
      info('Nothing to rollback.');
    } else {
      for (final name in rolled) {
        info('Rolled back: $name');
      }
    }
    return 0;
  }
}

class _MigrateFreshCommand extends Command {
  final Application application;
  final List<Migration> Function() provider;
  _MigrateFreshCommand(this.application, this.provider);

  @override
  String get signature => 'migrate:fresh {--seed}';
  @override
  String get description => 'Drop all tables and re-run all migrations';

  @override
  Future<int> handle() async {
    final migrator = Migrator(application.db.connection(), provider());
    final ran = await migrator.fresh();
    info('Dropped all tables successfully.');
    for (final name in ran) {
      info('Migrated: $name');
    }
    if (option('seed') == true) {
      await application.artisan.call('db:seed', output: output);
    }
    return 0;
  }
}

class _MigrateStatusCommand extends Command {
  final Application application;
  final List<Migration> Function() provider;
  _MigrateStatusCommand(this.application, this.provider);

  @override
  String get signature => 'migrate:status';
  @override
  String get description => 'Show the status of each migration';

  @override
  Future<int> handle() async {
    final migrator = Migrator(application.db.connection(), provider());
    final ran = (await migrator.getRan()).toSet();
    for (final m in provider()) {
      final status = ran.contains(m.name) ? 'Ran' : 'Pending';
      line('  [$status] ${m.name}');
    }
    return 0;
  }
}

class _DbSeedCommand extends Command {
  final Application application;
  final Seeder Function() provider;
  _DbSeedCommand(this.application, this.provider);

  @override
  String get signature => 'db:seed';
  @override
  String get description => 'Seed the database with records';

  @override
  Future<int> handle() async {
    final seeder = provider()..db = application.db.connection();
    await seeder.run();
    info('Database seeding completed successfully.');
    return 0;
  }
}

class _MakeModelCommand extends Command {
  final Application application;
  _MakeModelCommand(this.application);
  @override
  String get signature => 'make:model {name}';
  @override
  String get description => 'Create a new Eloquent model class';
  @override
  int handle() {
    final name = argument('name');
    if (name == null || name.isEmpty) {
      error('Model name is required.');
      return 1;
    }
    final className = Str.studly(name);
    final fileName = '${Str.snake(className)}.dart';
    final path = application.appPath(p.join('models', fileName));
    application.files.put(
      path,
      "import '../../../laravel_dart.dart';\n\n"
      'class $className extends Model {\n'
      '  $className([super.initialAttributes]);\n'
      '}\n',
    );
    info('Model [$path] created successfully.');
    return 0;
  }
}

class _MakeControllerCommand extends Command {
  final Application application;
  _MakeControllerCommand(this.application);
  @override
  String get signature => 'make:controller {name}';
  @override
  String get description => 'Create a new controller class';
  @override
  int handle() {
    final name = argument('name');
    if (name == null || name.isEmpty) {
      error('Controller name is required.');
      return 1;
    }
    final className = Str.studly(name);
    final fileName = '${Str.snake(className)}.dart';
    final path = application.appPath(p.join('http', 'controllers', fileName));
    application.files.put(
      path,
      "import '../../../../laravel_dart.dart';\n"
      "import 'controller.dart';\n\n"
      'class $className extends Controller {\n'
      '  Response index(Request request) {\n'
      "    return Response('OK');\n"
      '  }\n'
      '}\n',
    );
    info('Controller [$path] created successfully.');
    return 0;
  }
}

class _MakeMigrationCommand extends Command {
  final Application application;
  _MakeMigrationCommand(this.application);
  @override
  String get signature => 'make:migration {name}';
  @override
  String get description => 'Create a new migration file';
  @override
  int handle() {
    final name = argument('name');
    if (name == null || name.isEmpty) {
      error('Migration name is required.');
      return 1;
    }
    final now = DateTime.now();
    final ts = '${now.year}_${now.month.toString().padLeft(2, '0')}_'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}';
    final snake = Str.snake(name);
    final className = Str.studly(name);
    final path =
        application.databasePath(p.join('migrations', 'm${ts}_$snake.dart'));
    application.files.put(
      path,
      "import '../../lib/laravel_dart.dart';\n\n"
      'class $className extends Migration {\n'
      '  @override\n'
      "  String get name => '${ts}_$snake';\n\n"
      '  @override\n'
      '  void up(SchemaBuilder schema) {\n'
      '    //\n'
      '  }\n\n'
      '  @override\n'
      '  void down(SchemaBuilder schema) {\n'
      '    //\n'
      '  }\n'
      '}\n',
    );
    info('Migration [$path] created successfully.');
    return 0;
  }
}

class _MakeCommandCommand extends Command {
  final Application application;
  _MakeCommandCommand(this.application);
  @override
  String get signature => 'make:command {name}';
  @override
  String get description => 'Create a new Artisan command';
  @override
  int handle() {
    final name = argument('name');
    if (name == null || name.isEmpty) {
      error('Command name is required.');
      return 1;
    }
    final className = Str.studly(name);
    final fileName = '${Str.snake(className)}.dart';
    final path = application.appPath(p.join('console', 'commands', fileName));
    application.files.put(
      path,
      "import '../../../../laravel_dart.dart';\n\n"
      'class $className extends Command {\n'
      '  @override\n'
      "  String get signature => 'app:${Str.kebab(className)}';\n\n"
      '  @override\n'
      "  String get description => 'Command description';\n\n"
      '  @override\n'
      '  int handle() {\n'
      '    return 0;\n'
      '  }\n'
      '}\n',
    );
    info('Console command [$path] created successfully.');
    return 0;
  }
}

class _ReverbStartCommand extends Command {
  final Application application;
  _ReverbStartCommand(this.application);

  @override
  String get signature => 'reverb:start {--host=} {--port=}';

  @override
  String get description => 'Start the Reverb WebSocket server';

  @override
  Future<int> handle() async {
    final host = (option('host') as String?) ??
        (application.config.get<String>('reverb.host') ?? '0.0.0.0');
    final port = int.tryParse((option('port') as String?) ?? '') ??
        (application.config.get<int>('reverb.port') ?? 8080);

    try {
      final server = await application.reverbServer.start(host: host, port: port);
      info('Starting Reverb server on [${server.address.host}:${server.port}].');
      info('Press Ctrl+C to stop the server.');
      await ProcessSignal.sigint.watch().first;
      await application.reverbServer.stop();
      return 0;
    } on SocketException catch (e) {
      error(
          'Failed to start Reverb server on $host:$port (${e.osError?.message ?? e.message}).');
      return 1;
    }
  }
}

class _ReverbInstallCommand extends Command {
  final Application application;
  _ReverbInstallCommand(this.application);

  @override
  String get signature => 'reverb:install';

  @override
  String get description => 'Install Reverb environment variables and configuration';

  @override
  int handle() {
    final appId = (100000 + DateTime.now().millisecondsSinceEpoch % 900000).toString();
    final appKey = Str.random(20).toLowerCase();
    final appSecret = Str.random(20).toLowerCase();

    final envFile = File(application.path('.env'));
    if (!envFile.existsSync()) {
      final example = File(application.path('.env.example'));
      if (example.existsSync()) {
        example.copySync(envFile.path);
      } else {
        envFile.writeAsStringSync('');
      }
    }

    var content = envFile.readAsStringSync();
    if (!content.contains('REVERB_APP_ID=')) {
      content = '$content\n'
          'REVERB_APP_ID=$appId\n'
          'REVERB_APP_KEY=$appKey\n'
          'REVERB_APP_SECRET=$appSecret\n'
          'REVERB_HOST="localhost"\n'
          'REVERB_PORT=8080\n'
          'REVERB_SCHEME=http\n';
      envFile.writeAsStringSync(content);
    }

    info('Reverb installed successfully.');
    return 0;
  }
}

class _PassportClientCommand extends Command {
  final Application application;
  _PassportClientCommand(this.application);

  @override
  String get signature => 'passport:client {--personal} {--password} {--name=}';

  @override
  String get description => 'Create a client for issuing access tokens';

  @override
  Future<int> handle() async {
    final isPersonal = option('personal') == true;
    final isPassword = option('password') == true;
    final name = (option('name') as String?) ??
        (isPersonal ? 'Personal Access Client' : 'Laravel Client');

    final client = await application.passport.createClient(
      name: name,
      redirect: 'http://localhost',
      personalAccess: isPersonal,
      password: isPassword,
      confidential: !isPersonal,
    );
    info('Client created successfully.');
    line('Client ID: ${client.id}');
    if (client.secret != null) {
      line('Client Secret: ${client.secret}');
    }
    return 0;
  }
}

class _TelescopeClearCommand extends Command {
  final Application application;
  _TelescopeClearCommand(this.application);

  @override
  String get signature => 'telescope:clear';

  @override
  String get description => 'Delete all Telescope entries from storage';

  @override
  Future<int> handle() async {
    await application.telescope.repository.clear();
    info('Telescope entries cleared.');
    return 0;
  }
}

class _TelescopePruneCommand extends Command {
  final Application application;
  _TelescopePruneCommand(this.application);

  @override
  String get signature => 'telescope:prune {--hours=}';

  @override
  String get description => 'Prune stale entries from the Telescope database';

  @override
  Future<int> handle() async {
    final hours = int.tryParse((option('hours') as String?) ?? '') ?? 24;
    final deleted = await application.telescope.repository.prune(
      DateTime.now().subtract(Duration(hours: hours)),
    );
    info('$deleted entries pruned.');
    return 0;
  }
}
