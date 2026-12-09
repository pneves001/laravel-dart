part of '../builtin_commands.dart';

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
