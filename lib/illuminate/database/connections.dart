/// Concrete Database Connectors & Connections for MySQL, MariaDB, PostgreSQL, SQL Server, and SQLite.
library;

import 'dart:async';

import 'package:mssql_dart/mssql_dart.dart' as mssql;
import 'package:mysql_client/mysql_client.dart' as mysql;
import 'package:postgres/postgres.dart' as pg;

import 'database.dart';

/// Base class for asynchronous network database drivers (MySQL, MariaDB, PostgreSQL, SQL Server).
abstract class AsyncNetworkDatabaseConnection extends DatabaseConnection {
  final Map<String, dynamic> config;

  AsyncNetworkDatabaseConnection(this.config);

  @override
  String get databaseName => config['database']?.toString() ?? 'laravel';

  String get host => config['host']?.toString() ?? '127.0.0.1';
  int get port => int.tryParse(config['port']?.toString() ?? '') ?? defaultPort;
  int get defaultPort;
  String get username => config['username']?.toString() ?? 'root';
  String get password => config['password']?.toString() ?? '';

  Never _syncUnsupported(String method) {
    throw UnsupportedError(
      '[$driverName] is an asynchronous network driver in Dart. Use ${method}Async() instead.',
    );
  }

  @override
  List<Map<String, dynamic>> select(String sql,
          [List<Object?> bindings = const []]) =>
      _syncUnsupported('select');

  @override
  int insert(String sql, [List<Object?> bindings = const []]) =>
      _syncUnsupported('insert');

  @override
  int update(String sql, [List<Object?> bindings = const []]) =>
      _syncUnsupported('update');

  @override
  int delete(String sql, [List<Object?> bindings = const []]) =>
      _syncUnsupported('delete');

  @override
  void statement(String sql, [List<Object?> bindings = const []]) =>
      _syncUnsupported('statement');

  @override
  T transaction<T>(T Function() action) => _syncUnsupported('transaction');

  @override
  void close() {
    unawaited(closeAsync());
  }
}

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

/// MariaDB database connection (`mariadb` driver) using MariaDB grammars over `mysql_client`.
class MariaDbDatabaseConnection extends MySqlDatabaseConnection {
  MariaDbDatabaseConnection(super.config);

  @override
  String get driverName => 'mariadb';

  @override
  QueryGrammar get queryGrammar => const MariaDbGrammar();

  @override
  SchemaGrammar get schemaGrammar => const MariaDbSchemaGrammar();
}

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

/// Laravel ConnectionFactory (`Illuminate\Database\Connectors\ConnectionFactory`).
///
/// Supports `sqlite`, `mysql`, `mariadb`, `pgsql`, and `sqlsrv` drivers as well as
/// `url` DSN configuration strings.
class ConnectionFactory {
  const ConnectionFactory();

  /// Parse a `DB_URL` DSN string into a normalized connection config map.
  Map<String, dynamic> parseUrl(String url, [Map<String, dynamic> base = const {}]) {
    final uri = Uri.parse(url);
    final scheme = uri.scheme.toLowerCase();
    final driver = switch (scheme) {
      'postgres' || 'postgresql' => 'pgsql',
      'sqlserver' || 'mssql' => 'sqlsrv',
      'sqlite3' => 'sqlite',
      'mongodb+srv' => 'mongodb',
      _ => scheme,
    };

    String? username;
    String? password;
    if (uri.userInfo.isNotEmpty) {
      final parts = uri.userInfo.split(':');
      username = Uri.decodeComponent(parts.first);
      if (parts.length > 1) {
        password = Uri.decodeComponent(parts.sublist(1).join(':'));
      }
    }

    final dbPath = uri.path.startsWith('/') && driver != 'sqlite'
        ? uri.path.substring(1)
        : uri.path;

    return {
      ...base,
      'driver': driver,
      if (driver == 'mongodb') 'dsn': url,
      if (scheme == 'mongodb+srv') 'srv': true,
      if (uri.host.isNotEmpty) 'host': uri.host,
      if (uri.hasPort) 'port': uri.port,
      if (dbPath.isNotEmpty) 'database': dbPath,
      if (username != null) 'username': username,
      if (password != null) 'password': password,
      ...uri.queryParameters,
    };
  }

  DatabaseConnection make(Map<String, dynamic> rawConfig, [String? name]) {
    final url = rawConfig['url']?.toString();
    final config = (url != null && url.isNotEmpty)
        ? parseUrl(url, rawConfig)
        : rawConfig;

    final driver = config['driver']?.toString().toLowerCase();
    if (driver == null || driver.isEmpty) {
      throw ArgumentError('A driver must be specified for connection [$name].');
    }

    switch (driver) {
      case 'sqlite':
        final dbPath = config['database']?.toString() ?? ':memory:';
        final fk = config['foreign_key_constraints'] != false;
        return SqliteConnection.open(dbPath, foreignKeys: fk);
      case 'mysql':
        return MySqlDatabaseConnection(config);
      case 'mariadb':
        return MariaDbDatabaseConnection(config);
      case 'pgsql':
      case 'postgres':
      case 'postgresql':
        return PostgresDatabaseConnection(config);
      case 'sqlsrv':
      case 'mssql':
        return SqlServerDatabaseConnection(config);
      case 'mongodb':
      case 'mongo':
        return MongoDbConnection(config);
      default:
        throw UnsupportedError('Unsupported database driver [$driver].');
    }
  }
}
