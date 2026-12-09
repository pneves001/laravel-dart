part of 'session.dart';

/// Session Manager (`Illuminate\Session\SessionManager`).
class SessionManager {
  final Map<String, SessionHandlerContract> _handlers = {};
  String _defaultDriver;
  final String cookieName;

  SessionManager({
    String defaultDriver = 'array',
    this.cookieName = 'laravel_session',
    Map<String, SessionHandlerContract>? handlers,
  }) : _defaultDriver = defaultDriver {
    _handlers['array'] = ArraySessionHandler();
    if (handlers != null) _handlers.addAll(handlers);
  }

  void addHandler(String driver, SessionHandlerContract handler) =>
      _handlers[driver] = handler;

  void setDefaultDriver(String driver) => _defaultDriver = driver;

  SessionStore driver([String? name]) {
    final key = name ?? _defaultDriver;
    final handler = _handlers[key] ?? _handlers['array']!;
    return SessionStore(cookieName, handler);
  }
}
