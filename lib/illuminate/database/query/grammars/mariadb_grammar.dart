part of '../../grammars.dart';

/// MariaDB Query Grammar (`Illuminate\Database\Query\Grammars\MariaDbGrammar`).
class MariaDbGrammar extends MySqlGrammar {
  const MariaDbGrammar();

  @override
  String get driverName => 'mariadb';
}
