part of 'connections.dart';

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
