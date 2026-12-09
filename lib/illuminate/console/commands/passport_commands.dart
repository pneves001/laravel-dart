part of '../builtin_commands.dart';

class _PassportClientCommand extends Command {
  final Application application;
  _PassportClientCommand(this.application);

  @override
  String get signature => 'passport:client {--personal} {--password} {--name=}';

  @override
  String get description => 'Create a client for issuing access tokens';

  @override
  Future<int> handle() async {
    final isPersonal = option('personal') == true;
    final isPassword = option('password') == true;
    final name = (option('name') as String?) ??
        (isPersonal ? 'Personal Access Client' : 'Laravel Client');

    final client = await application.passport.createClient(
      name: name,
      redirect: 'http://localhost',
      personalAccess: isPersonal,
      password: isPassword,
      confidential: !isPersonal,
    );
    info('Client created successfully.');
    line('Client ID: ${client.id}');
    if (client.secret != null) {
      line('Client Secret: ${client.secret}');
    }
    return 0;
  }
}
