part of '../builtin_commands.dart';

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
