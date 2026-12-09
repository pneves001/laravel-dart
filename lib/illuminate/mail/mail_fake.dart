part of 'mail.dart';

/// Stores outgoing emails in memory (`array` mailer / `Mail::fake()`).
class ArrayMailTransport implements MailTransport {
  final List<MailMessage> sent = [];

  @override
  void send(MailMessage message) => sent.add(message);

  void flush() => sent.clear();
}
