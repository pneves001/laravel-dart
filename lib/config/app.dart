import '../illuminate/support/support.dart';

/// Application configuration matching `config/app.php`.
Map<String, dynamic> appConfig() => {
      'name': Env.getString('APP_NAME', 'Laravel'),
      'env': Env.getString('APP_ENV', 'local'),
      'debug': Env.getBool(
        'APP_DEBUG',
        Env.getString('APP_ENV', 'production') == 'local',
      ),
      'trust_proxies': Env.getBool('TRUST_PROXIES', false),
      'url': Env.getString('APP_URL', 'http://localhost:8000'),
      'timezone': 'UTC',
      'locale': Env.getString('APP_LOCALE', 'en'),
      'fallback_locale': Env.getString('APP_FALLBACK_LOCALE', 'en'),
      'faker_locale': Env.getString('APP_FAKER_LOCALE', 'en_US'),
      'key': Env.getString('APP_KEY', ''),
      'cipher': 'AES-256-CBC',
      'maintenance': <String, dynamic>{
        'driver': Env.getString('APP_MAINTENANCE_DRIVER', 'file'),
        'store': Env.getString('APP_MAINTENANCE_STORE', 'database'),
      },
    };
