part of '../builtin_commands.dart';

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
