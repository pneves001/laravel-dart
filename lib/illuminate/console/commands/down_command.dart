part of '../builtin_commands.dart';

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
