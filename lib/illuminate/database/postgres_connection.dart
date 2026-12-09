part of 'connections.dart';

/// PostgreSQL database connection (`pgsql` driver) backed by `package:postgres`.
class PostgresDatabaseConnection extends AsyncNetworkDatabaseConnection {
  pg.Connection? _conn;

  PostgresDatabaseConnection(super.config);

  @override
  String get driverName => 'pgsql';

  @override
  int get defaultPort => 5432;

  @override
  QueryGrammar get queryGrammar => const PostgresGrammar();

  @override
  SchemaGrammar get schemaGrammar => const PostgresSchemaGrammar();

  pg.SslMode _parseSslMode() {
    switch (config['sslmode']?.toString().toLowerCase()) {
      case 'require':
        return pg.SslMode.require;
      case 'verify-full':
      case 'verifyfull':
        return pg.SslMode.verifyFull;
      case 'disable':
      default:
        return pg.SslMode.disable;
    }
  }

  Future<pg.Connection> _ensureConnected() async {
    if (_conn != null && _conn!.isOpen) return _conn!;
    final conn = await pg.Connection.open(
      pg.Endpoint(
        host: host,
        port: port,
        database: databaseName,
        username: username,
        password: password,
      ),
      settings: pg.ConnectionSettings(sslMode: _parseSslMode()),
    );
    _conn = conn;
    return conn;
  }

  @override
  Future<void> connect() async {
    await _ensureConnected();
  }

  pg.Sql _prepareSql(String sql, List<Object?> bindings) {
    if (bindings.isEmpty) return pg.Sql(sql);
    if (sql.contains('?')) {
      return pg.Sql.indexed(sql, substitution: '?');
    }
    return pg.Sql(sql);
  }

  @override
  Future<List<Map<String, dynamic>>> selectAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final conn = await _ensureConnected();
    final result = await conn.execute(
      _prepareSql(sql, bindings),
      parameters: bindings.isEmpty ? null : bindings,
    );
    return result.map((row) => row.toColumnMap()).toList();
  }

  @override
  Future<int> insertAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final conn = await _ensureConnected();
    final result = await conn.execute(
      _prepareSql(sql, bindings),
      parameters: bindings.isEmpty ? null : bindings,
    );
    if (result.isNotEmpty) {
      final first = result.first.toColumnMap();
      if (first['id'] is num) return (first['id'] as num).toInt();
    }
    return result.affectedRows;
  }

  @override
  Future<int> updateAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final conn = await _ensureConnected();
    final result = await conn.execute(
      _prepareSql(sql, bindings),
      parameters: bindings.isEmpty ? null : bindings,
    );
    return result.affectedRows;
  }

  @override
  Future<int> deleteAsync(String sql,
      [List<Object?> bindings = const []]) async {
    return updateAsync(sql, bindings);
  }

  @override
  Future<void> statementAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final conn = await _ensureConnected();
    await conn.execute(
      _prepareSql(sql, bindings),
      parameters: bindings.isEmpty ? null : bindings,
    );
  }

  @override
  Future<T> transactionAsync<T>(FutureOr<T> Function() action) async {
    final conn = await _ensureConnected();
    return conn.runTx((_) async => await action());
  }

  @override
  Future<void> closeAsync() async {
    await _conn?.close();
    _conn = null;
  }
}
