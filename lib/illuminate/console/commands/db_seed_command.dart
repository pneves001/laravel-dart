part of '../builtin_commands.dart';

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
