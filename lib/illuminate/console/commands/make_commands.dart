part of '../builtin_commands.dart';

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
