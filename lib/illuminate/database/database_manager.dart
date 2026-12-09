part of 'database.dart';

/// Database Manager (`Illuminate\Database\DatabaseManager`).
class DatabaseManager {
  final Map<String, DatabaseConnection> _connections = {};
  final Map<String, Map<String, dynamic>> _configurations = {};
  final ConnectionFactory _factory;
  String _defaultConnection;

  DatabaseManager({
    String defaultConnection = 'sqlite',
    Map<String, DatabaseConnection>? connections,
    Map<String, Map<String, dynamic>>? configurations,
    ConnectionFactory? factory,
  })  : _defaultConnection = defaultConnection,
        _factory = factory ?? ConnectionFactory() {
    if (connections != null) _connections.addAll(connections);
    if (configurations != null) _configurations.addAll(configurations);
  }

  void addConnection(String name, DatabaseConnection conn) =>
      _connections[name] = conn;

  void addConfiguration(String name, Map<String, dynamic> config) =>
      _configurations[name] = Map<String, dynamic>.from(config);

  void setDefaultConnection(String name) => _defaultConnection = name;

  String getDefaultConnection() => _defaultConnection;

  List<String> getConfiguredConnections() =>
      {..._configurations.keys, ..._connections.keys}.toList()..sort();

  DatabaseConnection connection([String? name]) {
    final key = name ?? _defaultConnection;
    if (_connections.containsKey(key)) {
      return _connections[key]!;
    }
    final cfg = _configurations[key];
    if (cfg != null) {
      final created = _factory.make(cfg, key);
      _connections[key] = created;
      return created;
    }
    throw StateError('Database connection [$key] not configured.');
  }

  QueryBuilder table(String tableName, [String? connectionName]) =>
      connection(connectionName).table(tableName);

  void closeAll() {
    for (final c in _connections.values) {
      c.close();
    }
  }

  Future<void> closeAllAsync() async {
    for (final c in _connections.values) {
      await c.closeAsync();
    }
  }
}
