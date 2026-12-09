part of 'connections.dart';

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
