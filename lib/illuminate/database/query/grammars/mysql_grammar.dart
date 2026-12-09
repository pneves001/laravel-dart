part of '../../grammars.dart';

/// MySQL Query Grammar (`Illuminate\Database\Query\Grammars\MySqlGrammar`).
class MySqlGrammar extends QueryGrammar {
  const MySqlGrammar();

  @override
  String get driverName => 'mysql';

  @override
  String wrapSegment(String segment) =>
      segment == '*' ? '*' : '`${segment.replaceAll('`', '``')}`';
}
