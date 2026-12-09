import '../illuminate/support/support.dart';

/// Mail configuration matching `config/mail.php`.
Map<String, dynamic> mailConfig() => {
      'default': Env.getString('MAIL_MAILER', 'log'),
      'mailers': <String, dynamic>{
        'smtp': <String, dynamic>{
          'transport': 'smtp',
          'scheme': Env.get('MAIL_SCHEME'),
          'url': Env.get('MAIL_URL'),
          'host': Env.getString('MAIL_HOST', '127.0.0.1'),
          'port': Env.getInt('MAIL_PORT', 2525),
          'username': Env.get('MAIL_USERNAME'),
          'password': Env.get('MAIL_PASSWORD'),
          'timeout': null,
        },
        'log': <String, dynamic>{
          'transport': 'log',
          'channel': Env.get('MAIL_LOG_CHANNEL'),
        },
        'array': <String, dynamic>{
          'transport': 'array',
        },
      },
      'from': <String, dynamic>{
        'address': Env.getString('MAIL_FROM_ADDRESS', 'hello@example.com'),
        'name': Env.getString(
          'MAIL_FROM_NAME',
          Env.getString('APP_NAME', 'Laravel'),
        ),
      },
    };
