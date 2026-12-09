part of 'dispatcher.dart';

/// Test fake for `Event::fake()` assertions.
class EventFake extends Dispatcher {
  final List<Object> dispatched = [];
  final Set<String>? _eventsToFake;

  EventFake([Iterable<Object>? eventsToFake])
      : _eventsToFake = eventsToFake?.map((e) => e is String ? e : e.toString()).toSet();

  @override
  List<dynamic> dispatch(Object event, [dynamic payload, bool halt = false]) {
    final name = event is String ? event : event.runtimeType.toString();
    if (_eventsToFake == null || _eventsToFake.contains(name)) {
      dispatched.add(event);
      return const [];
    }
    return super.dispatch(event, payload, halt);
  }

  bool hasDispatched(Object eventTypeOrName, [bool Function(dynamic)? test]) {
    final target = eventTypeOrName is String
        ? eventTypeOrName
        : eventTypeOrName.toString();
    return dispatched.any((e) {
      final name = e is String ? e : e.runtimeType.toString();
      if (name != target) return false;
      return test == null || test(e);
    });
  }

  void assertDispatched(Object eventTypeOrName, [bool Function(dynamic)? test]) {
    if (!hasDispatched(eventTypeOrName, test)) {
      throw StateError('The expected [$eventTypeOrName] event was not dispatched.');
    }
  }

  void assertNotDispatched(Object eventTypeOrName) {
    if (hasDispatched(eventTypeOrName)) {
      throw StateError('The unexpected [$eventTypeOrName] event was dispatched.');
    }
  }

  void assertNothingDispatched() {
    if (dispatched.isNotEmpty) {
      throw StateError('${dispatched.length} unexpected events were dispatched.');
    }
  }
}
