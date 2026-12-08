/// Illuminate\Events ported to Dart.
library;

import '../contracts/contracts.dart';
import '../support/support.dart';

/// Base interface for event subscribers.
abstract class EventSubscriber {
  void subscribe(Dispatcher events);
}

/// Event dispatcher matching `Illuminate\Events\Dispatcher`.
class Dispatcher implements EventDispatcherContract {
  final Map<String, List<Function>> _listeners = {};
  final Map<String, List<Function>> _wildcards = {};

  String _eventName(Object event) {
    if (event is String) return event;
    if (event is Type) return event.toString();
    return event.runtimeType.toString();
  }

  @override
  void listen(Object events, Function listener) {
    final list = events is Iterable ? events.cast<Object>() : <Object>[events];
    for (final evt in list) {
      final name = _eventName(evt);
      if (name.contains('*')) {
        _wildcards.putIfAbsent(name, () => []).add(listener);
      } else {
        _listeners.putIfAbsent(name, () => []).add(listener);
      }
    }
  }

  @override
  bool hasListeners(String eventName) {
    if ((_listeners[eventName]?.isNotEmpty ?? false)) return true;
    for (final pattern in _wildcards.keys) {
      if (Str.isMatch(pattern, eventName) && (_wildcards[pattern]?.isNotEmpty ?? false)) {
        return true;
      }
    }
    return false;
  }

  void subscribe(EventSubscriber subscriber) {
    subscriber.subscribe(this);
  }

  @override
  List<dynamic> dispatch(Object event, [dynamic payload, bool halt = false]) {
    final name = _eventName(event);
    final listeners = _getListeners(name);
    final responses = <dynamic>[];

    for (final listener in listeners) {
      final dynamic result;
      if (event is String) {
        result = payload == null ? listener() : listener(payload);
      } else {
        result = listener(event);
      }
      if (halt && result != null) {
        return [result];
      }
      if (result == false) {
        break;
      }
      responses.add(result);
    }
    return responses;
  }

  @override
  dynamic until(Object event, [dynamic payload]) {
    final res = dispatch(event, payload, true);
    return res.isEmpty ? null : res.first;
  }

  List<Function> _getListeners(String eventName) {
    final matched = <Function>[...?_listeners[eventName]];
    _wildcards.forEach((pattern, fns) {
      if (Str.isMatch(pattern, eventName)) {
        matched.addAll(fns);
      }
    });
    return matched;
  }

  @override
  void forget(String event) {
    if (event.contains('*')) {
      _wildcards.remove(event);
    } else {
      _listeners.remove(event);
    }
  }

  void flush() {
    _listeners.clear();
    _wildcards.clear();
  }
}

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
