/// Concrete Database Connectors & Connections for MySQL, MariaDB, PostgreSQL, SQL Server, and SQLite.
library;

import 'dart:async';
import 'dart:io';

import 'package:mssql_dart/mssql_dart.dart' as mssql;
import 'package:mysql_client/mysql_client.dart' as mysql;
import 'package:postgres/postgres.dart' as pg;
import 'package:sqlite3/sqlite3.dart' as sq;

import 'database.dart';

part 'sqlite_connection.dart';
part 'mysql_connection.dart';
part 'mariadb_connection.dart';
part 'postgres_connection.dart';
part 'sql_server_connection.dart';
part 'connection_factory.dart';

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
