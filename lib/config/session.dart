import 'package:path/path.dart' as p;

import '../illuminate/support/support.dart';

/// Session configuration matching `config/session.php`.
Map<String, dynamic> sessionConfig(String basePath) => {
      'driver': Env.getString('SESSION_DRIVER', 'array'),
      'lifetime': Env.getInt('SESSION_LIFETIME', 120),
      'expire_on_close': Env.getBool('SESSION_EXPIRE_ON_CLOSE', false),
      'encrypt': Env.getBool('SESSION_ENCRYPT', false),
      'files': p.join(basePath, 'storage', 'framework', 'sessions'),
      'connection': Env.get('SESSION_CONNECTION'),
      'table': Env.getString('SESSION_TABLE', 'sessions'),
      'store': Env.get('SESSION_STORE'),
      'lottery': [2, 100],
      'cookie': Env.getString(
        'SESSION_COOKIE',
        '${Str.slug(Env.getString('APP_NAME', 'laravel'))}-session',
      ),
      'path': Env.getString('SESSION_PATH', '/'),
      'domain': Env.get('SESSION_DOMAIN'),
      'secure': Env.getBool('SESSION_SECURE_COOKIE', false),
      'http_only': Env.getBool('SESSION_HTTP_ONLY', true),
      'same_site': Env.getString('SESSION_SAME_SITE', 'lax'),
      'partitioned': Env.getBool('SESSION_PARTITIONED_COOKIE', false),
      'serialization': 'json',
    };
