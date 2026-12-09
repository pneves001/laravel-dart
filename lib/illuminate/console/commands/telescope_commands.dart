part of '../builtin_commands.dart';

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
