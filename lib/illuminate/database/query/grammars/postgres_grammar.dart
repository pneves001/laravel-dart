part of '../../grammars.dart';

/// PostgreSQL Query Grammar (`Illuminate\Database\Query\Grammars\PostgresGrammar`).
class PostgresGrammar extends QueryGrammar {
  const PostgresGrammar();

  @override
  String get driverName => 'pgsql';

  @override
  String parameter(int position) => '\$$position';

  @override
  String substitutePlaceholders(String sqlWithQuestions) {
    var index = 0;
    return sqlWithQuestions.replaceAllMapped(RegExp(r'\?'), (_) {
      index++;
      return '\$$index';
    });
  }
}
