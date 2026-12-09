part of '../builtin_commands.dart';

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
