import 'package:path/path.dart' as p;

import '../illuminate/support/support.dart';

/// Logging configuration matching `config/logging.php`.
Map<String, dynamic> loggingConfig(String basePath) => {
      'default': Env.getString('LOG_CHANNEL', 'single'),
      'deprecations': <String, dynamic>{
        'channel': Env.getString('LOG_DEPRECATIONS_CHANNEL', 'null'),
        'trace': Env.getBool('LOG_DEPRECATIONS_TRACE', false),
      },
      'channels': <String, dynamic>{
        'stack': <String, dynamic>{
          'driver': 'stack',
          'channels': Env.getString('LOG_STACK', 'single').split(','),
          'ignore_exceptions': false,
        },
        'single': <String, dynamic>{
          'driver': 'single',
          'path': p.join(basePath, 'storage', 'logs', 'laravel.log'),
          'level': Env.getString('LOG_LEVEL', 'debug'),
          'replace_placeholders': true,
        },
        'daily': <String, dynamic>{
          'driver': 'daily',
          'path': p.join(basePath, 'storage', 'logs', 'laravel.log'),
          'level': Env.getString('LOG_LEVEL', 'debug'),
          'max_files': Env.getInt('LOG_DAILY_DAYS', 14),
          'replace_placeholders': true,
        },
      },
    };
