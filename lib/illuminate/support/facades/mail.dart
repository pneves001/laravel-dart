import '../../mail/mail.dart';
import 'helpers.dart';

class Mail {
  Mail._();
  static PendingMail to(Object users) => app().mail.to(users);
  static ArrayMailTransport fake() => app().mail.fake();
}
