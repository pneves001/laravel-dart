import 'helpers.dart';

class Event {
  Event._();
  static void listen(Object events, Function listener) => app().events.listen(events, listener);
  static List<dynamic> dispatch(Object event, [dynamic payload, bool halt = false]) =>
      app().events.dispatch(event, payload, halt);
}
