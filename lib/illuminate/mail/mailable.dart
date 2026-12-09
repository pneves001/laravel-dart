part of 'mail.dart';

/// Email message payload (`Illuminate\Mail\Message`).
class MailMessage {
  final List<String> to = [];
  final List<String> cc = [];
  final List<String> bcc = [];
  String? from;
  String subject = '';
  String? htmlBody;
  String? textBody;

  Map<String, dynamic> toMap() => {
        'from': from,
        'to': to,
        'cc': cc,
        'bcc': bcc,
        'subject': subject,
        'html': htmlBody,
        'text': textBody,
      };
}

/// Abstract Mailable (`Illuminate\Mail\Mailable`).
abstract class Mailable {
  String subjectText() => runtimeType.toString();
  String? fromAddress() => null;
  String buildHtml();
  String? buildText() => null;

  MailMessage buildMessage(List<String> recipients, {String? defaultFrom}) {
    final msg = MailMessage()
      ..from = fromAddress() ?? defaultFrom
      ..to.addAll(recipients)
      ..subject = subjectText()
      ..htmlBody = buildHtml()
      ..textBody = buildText();
    return msg;
  }
}

/// Mail transport contract.
abstract class MailTransport {
  FutureOr<void> send(MailMessage message);
}

/// Logs outgoing emails (`log` mailer).
class LogMailTransport implements MailTransport {
  final Logger logger;
  LogMailTransport(this.logger);

  @override
  void send(MailMessage message) {
    logger.info(
      'Mail sent to ${message.to.join(', ')} | Subject: ${message.subject}',
      message.toMap(),
    );
  }
}
