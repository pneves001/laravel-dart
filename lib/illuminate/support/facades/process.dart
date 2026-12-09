import '../../process/process.dart';
import 'helpers.dart';

class ProcessFacade {
  ProcessFacade._();
  static Future<ProcessResult> run(String executable, [List<String> args = const []]) =>
      app().process.run(executable, args);
  static void fake(Map<String, ProcessResult> stubs) => app().process.fake(stubs);
}
