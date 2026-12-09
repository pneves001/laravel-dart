part of '../builtin_commands.dart';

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
