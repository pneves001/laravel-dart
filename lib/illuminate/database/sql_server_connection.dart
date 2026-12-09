part of 'connections.dart';

/// Microsoft SQL Server database connection (`sqlsrv` driver) backed by `package:mssql_dart`.
class SqlServerDatabaseConnection extends AsyncNetworkDatabaseConnection {
  mssql.MssqlConnection? _conn;

  SqlServerDatabaseConnection(super.config);

  @override
  String get driverName => 'sqlsrv';

  @override
  int get defaultPort => 1433;

  @override
  QueryGrammar get queryGrammar => const SqlServerGrammar();

  @override
  SchemaGrammar get schemaGrammar => const SqlServerSchemaGrammar();

  Future<mssql.MssqlConnection> _ensureConnected() async {
    if (_conn != null) return _conn!;
    final settings = mssql.MssqlConnectionSettings(
      host: host,
      port: port,
      database: databaseName,
      username: username,
      password: password,
      encrypt: config['encrypt'] != false && config['encrypt'] != 'false',
      trustServerCertificate: config['trust_server_certificate'] == true ||
          config['trust_server_certificate'] == 'true',
    );
    final conn = await mssql.MssqlConnection.connect(settings);
    _conn = conn;
    return conn;
  }

  @override
  Future<void> connect() async {
    await _ensureConnected();
  }

  @override
  Future<List<Map<String, dynamic>>> selectAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final conn = await _ensureConnected();
    final rows = await conn.queryMaps(
      sql,
      parameters: bindings.isEmpty ? null : bindings,
      placeholder: mssql.PlaceholderIdentifier.onlyQuestionMark,
    );
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  @override
  Future<int> insertAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final conn = await _ensureConnected();
    return conn.execute(
      sql,
      parameters: bindings.isEmpty ? null : bindings,
      placeholder: mssql.PlaceholderIdentifier.onlyQuestionMark,
    );
  }

  @override
  Future<int> updateAsync(String sql,
      [List<Object?> bindings = const []]) async {
    recordQuery(sql, bindings);
    final conn = await _ensureConnected();
    return conn.execute(
      sql,
      parameters: bindings.isEmpty ? null : bindings,
      placeholder: mssql.PlaceholderIdentifier.onlyQuestionMark,
    );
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
      sql,
      parameters: bindings.isEmpty ? null : bindings,
      placeholder: mssql.PlaceholderIdentifier.onlyQuestionMark,
    );
  }

  @override
  Future<T> transactionAsync<T>(FutureOr<T> Function() action) async {
    final conn = await _ensureConnected();
    return conn.transaction((_) async => await action());
  }

  @override
  Future<void> closeAsync() async {
    await _conn?.close();
    _conn = null;
  }
}
