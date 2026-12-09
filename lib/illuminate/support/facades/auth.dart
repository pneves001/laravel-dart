import '../../contracts/contracts.dart';
import 'helpers.dart';

class Auth {
  Auth._();
  static GuardContract guard([String? name]) => app().auth.guard(name);
}
