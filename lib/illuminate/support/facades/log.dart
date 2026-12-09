import '../../log/log.dart';
import 'helpers.dart';

class Log {
  Log._();
  static Logger channel([String? name]) => app().log.channel(name);
  static void info(String msg, [Map<String, dynamic> ctx = const {}]) =>
      app().log.info(msg, ctx);
  static void error(String msg, [Map<String, dynamic> ctx = const {}]) =>
      app().log.error(msg, ctx);
  static void warning(String msg, [Map<String, dynamic> ctx = const {}]) =>
      app().log.warning(msg, ctx);
  static void debug(String msg, [Map<String, dynamic> ctx = const {}]) =>
      app().log.debug(msg, ctx);
}
