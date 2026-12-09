import 'helpers.dart';

class Bus {
  Bus._();
  static Future<dynamic> dispatch(Object command) => app().bus.dispatch(command);
  static Future<dynamic> dispatchSync(Object command) => app().bus.dispatchSync(command);
}
