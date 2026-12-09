import '../../console/console.dart';
import 'helpers.dart';

class Artisan {
  Artisan._();
  static Future<int> call(String commandLine, {CommandOutput? output}) =>
      app().artisan.call(commandLine, output: output);
  static ClosureCommand command(
    String signature,
    Function(ClosureCommand cmd) callback,
  ) =>
      app().artisan.command(signature, callback);
}
