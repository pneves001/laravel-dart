part of '../builtin_commands.dart';

class _KeyGenerateCommand extends Command {
  final Application application;
  _KeyGenerateCommand(this.application);
  @override
  String get signature => 'key:generate {--show}';
  @override
  String get description => 'Set the application key';
  @override
  int handle() {
    final key = Encrypter.generateAppKey();
    if (option('show') == true) {
      comment(key);
      return 0;
    }
    final envFile = File(application.path('.env'));
    if (!envFile.existsSync()) {
      final example = File(application.path('.env.example'));
      if (example.existsSync()) {
        example.copySync(envFile.path);
      } else {
        envFile.writeAsStringSync('APP_KEY=\n');
      }
    }
    var content = envFile.readAsStringSync();
    if (RegExp(r'^APP_KEY=.*$', multiLine: true).hasMatch(content)) {
      content = content.replaceFirst(
          RegExp(r'^APP_KEY=.*$', multiLine: true), 'APP_KEY=$key');
    } else {
      content = '$content\nAPP_KEY=$key\n';
    }
    envFile.writeAsStringSync(content);
    application.config.set('app.key', key);
    application.encrypter = Encrypter.fromAppKey(key);
    info('Application key set successfully.');
    return 0;
  }
}
