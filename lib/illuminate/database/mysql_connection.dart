part of 'connections.dart';

/// MySQL database connection (`mysql` driver) backed by `package:mysql_client`.
class MySqlDatabaseConnection extends AsyncNetworkDatabaseConnection {
  mysql.MySQLConnection? _conn;

  MySqlDatabaseConnection(super.config);

  @override
  String get driverName => 'mysql';

  @override
  int get defaultPort => 3306;

  @override
  QueryGrammar get queryGrammar => const MySqlGrammar();

  @override
  SchemaGrammar get schemaGrammar => const MySqlSchemaGrammar();

  Future<mysql.MySQLConnection> _ensureConnected() async {
    if (_conn != null && _conn!.connected) return _conn!;
    final secure = config['ssl'] == true;
    final collation =
        config['collation']?.toString() ?? 'utf8mb4_unicode_ci';
    final conn = await mysql.MySQLConnection.createConnection(
      host: host,
      port: port,
      userName: username,
      password: password,
      databaseName: databaseName.isEmpty ? null : databaseName,
      secure: secure,
      collation: collation,
    );
    await conn.connect();
    _conn = conn;
    return conn;
  }

  @override
  Future<void> connect() async {
    await _ensureConnected();
  }

  Future<mysql.IResultSet> _runSql(String sql, List<Object?> bindings) async {
    recordQuery(sql, bindings);
    final conn = await _ensureConnected();
    if (bindings.isEmpty) {
      return conn.execute(sql);
    }
    final stmt = await conn.prepare(sql);
    try {
      return await stmt.execute(bindings);
    } finally {
      await stmt.deallocate();
    }
  }

  @override
  Future<List<Map<String, dynamic>>> selectAsync(String sql,
      [List<Object?> bindings = const []]) async {
    final res = await _runSql(sql, bindings);
    return res.rows.map((r) => r.typedAssoc()).toList();
  }

  @override
  Future<int> insertAsync(String sql,
      [List<Object?> bindings = const []]) async {
    final res = await _runSql(sql, bindings);
    return res.lastInsertID.toInt();
  }

  @override
  Future<int> updateAsync(String sql,
      [List<Object?> bindings = const []]) async {
    final res = await _runSql(sql, bindings);
    return res.affectedRows.toInt();
  }

  @override
  Future<int> deleteAsync(String sql,
      [List<Object?> bindings = const []]) async {
    final res = await _runSql(sql, bindings);
    return res.affectedRows.toInt();
  }

  @override
  Future<void> statementAsync(String sql,
      [List<Object?> bindings = const []]) async {
    await _runSql(sql, bindings);
  }

  @override
  Future<T> transactionAsync<T>(FutureOr<T> Function() action) async {
    final conn = await _ensureConnected();
    return conn.transactional((_) async => await action());
  }

  @override
  Future<void> closeAsync() async {
    await _conn?.close();
    _conn = null;
  }
}
