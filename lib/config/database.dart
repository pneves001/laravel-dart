import 'package:path/path.dart' as p;

import '../illuminate/support/support.dart';

/// Database configuration matching `config/database.php`.
Map<String, dynamic> databaseConfig(String basePath) => {
      'default': Env.getString('DB_CONNECTION', 'sqlite'),
      'connections': <String, dynamic>{
        'sqlite': <String, dynamic>{
          'driver': 'sqlite',
          'url': Env.get('DB_URL'),
          'database': Env.getString(
            'DB_DATABASE',
            p.join(basePath, 'database', 'database.sqlite'),
          ),
          'foreign_key_constraints': Env.getBool('DB_FOREIGN_KEYS', true),
        },
        'mysql': <String, dynamic>{
          'driver': 'mysql',
          'url': Env.get('DB_URL'),
          'host': Env.getString('DB_HOST', '127.0.0.1'),
          'port': Env.getString('DB_PORT', '3306'),
          'database': Env.getString('DB_DATABASE', 'laravel'),
          'username': Env.getString('DB_USERNAME', 'root'),
          'password': Env.getString('DB_PASSWORD', ''),
          'charset': Env.getString('DB_CHARSET', 'utf8mb4'),
          'collation': Env.getString('DB_COLLATION', 'utf8mb4_unicode_ci'),
        },
        'mariadb': <String, dynamic>{
          'driver': 'mariadb',
          'url': Env.get('DB_URL'),
          'host': Env.getString('DB_HOST', '127.0.0.1'),
          'port': Env.getString('DB_PORT', '3306'),
          'database': Env.getString('DB_DATABASE', 'laravel'),
          'username': Env.getString('DB_USERNAME', 'root'),
          'password': Env.getString('DB_PASSWORD', ''),
          'charset': Env.getString('DB_CHARSET', 'utf8mb4'),
          'collation': Env.getString('DB_COLLATION', 'utf8mb4_unicode_ci'),
        },
        'pgsql': <String, dynamic>{
          'driver': 'pgsql',
          'url': Env.get('DB_URL'),
          'host': Env.getString('DB_HOST', '127.0.0.1'),
          'port': Env.getString('DB_PORT', '5432'),
          'database': Env.getString('DB_DATABASE', 'laravel'),
          'username': Env.getString('DB_USERNAME', 'root'),
          'password': Env.getString('DB_PASSWORD', ''),
          'charset': Env.getString('DB_CHARSET', 'utf8'),
          'sslmode': Env.getString('DB_SSLMODE', 'disable'),
        },
        'sqlsrv': <String, dynamic>{
          'driver': 'sqlsrv',
          'url': Env.get('DB_URL'),
          'host': Env.getString('DB_HOST', 'localhost'),
          'port': Env.getString('DB_PORT', '1433'),
          'database': Env.getString('DB_DATABASE', 'laravel'),
          'username': Env.getString('DB_USERNAME', 'root'),
          'password': Env.getString('DB_PASSWORD', ''),
          'encrypt': Env.getBool('DB_ENCRYPT', true),
          'trust_server_certificate': Env.getBool(
            'DB_TRUST_SERVER_CERTIFICATE',
            false,
          ),
        },
        'mongodb': <String, dynamic>{
          'driver': 'mongodb',
          'dsn': Env.get('MONGODB_URI') ?? Env.get('DB_URL'),
          'host': Env.getString('MONGODB_HOST', '127.0.0.1'),
          'port': Env.getString('MONGODB_PORT', '27017'),
          'database': Env.getString('MONGODB_DATABASE', 'laravel'),
          'username': Env.getString('MONGODB_USERNAME', ''),
          'password': Env.getString('MONGODB_PASSWORD', ''),
          'auth_database': Env.getString('MONGODB_AUTH_DATABASE', 'admin'),
        },
      },
      'migrations': <String, dynamic>{
        'table': 'migrations',
        'update_date_on_publish': true,
      },
    };
