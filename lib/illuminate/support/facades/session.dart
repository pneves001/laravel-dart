import '../../session/session.dart';
import 'helpers.dart';

class Session {
  Session._();
  static SessionManager get manager => app().session;
}
