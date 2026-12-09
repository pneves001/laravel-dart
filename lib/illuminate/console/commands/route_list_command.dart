part of '../builtin_commands.dart';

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
