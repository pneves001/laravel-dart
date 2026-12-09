part of 'mail.dart';

/// Pending fluent mail builder (`Mail::to(...)`).
class PendingMail {
  final Mailer mailer;
  final List<String> _to;
  final List<String> _cc = [];
  final List<String> _bcc = [];

  PendingMail(this.mailer, this._to);

  PendingMail cc(List<String> addresses) {
    _cc.addAll(addresses);
    return this;
  }

  PendingMail bcc(List<String> addresses) {
    _bcc.addAll(addresses);
    return this;
  }

  Future<void> send(Mailable mailable) async {
    final msg = mailable.buildMessage(_to, defaultFrom: mailer.defaultFrom)
      ..cc.addAll(_cc)
      ..bcc.addAll(_bcc);
    await mailer.sendMessage(msg);
  }
}

/// Mailer (`Illuminate\Mail\Mailer`).
class Mailer {
  final MailTransport transport;
  final String? defaultFrom;

  Mailer(this.transport, {this.defaultFrom});

  PendingMail to(Object users) {
    final addresses = users is Iterable<String> ? users.toList() : [users.toString()];
    return PendingMail(this, addresses);
  }

  Future<void> sendMessage(MailMessage message) async {
    await transport.send(message);
  }
}

/// Mail Manager (`Illuminate\Mail\MailManager`).
class MailManager {
  final Map<String, Mailer> _mailers = {};
  final String _defaultMailer;
  ArrayMailTransport? _fakeTransport;

  MailManager({
    String defaultMailer = 'array',
    Map<String, Mailer>? mailers,
  }) : _defaultMailer = defaultMailer {
    _mailers['array'] = Mailer(ArrayMailTransport());
    if (mailers != null) _mailers.addAll(mailers);
  }

  void addMailer(String name, Mailer mailer) => _mailers[name] = mailer;

  Mailer mailer([String? name]) {
    if (_fakeTransport != null) {
      return Mailer(_fakeTransport!, defaultFrom: 'hello@example.com');
    }
    final key = name ?? _defaultMailer;
    return _mailers[key] ?? (throw StateError('Mailer [$key] not defined.'));
  }

  PendingMail to(Object users) => mailer().to(users);

  ArrayMailTransport fake() {
    _fakeTransport = ArrayMailTransport();
    return _fakeTransport!;
  }

  void assertSent(bool Function(MailMessage msg) predicate) {
    final sent = _fakeTransport?.sent ?? const <MailMessage>[];
    if (!sent.any(predicate)) {
      throw StateError('Expected mailable was not sent.');
    }
  }
}
