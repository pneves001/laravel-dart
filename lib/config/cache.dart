import 'package:path/path.dart' as p;

import '../illuminate/support/support.dart';

/// Cache configuration matching `config/cache.php`.
Map<String, dynamic> cacheConfig(String basePath) => {
      'default': Env.getString('CACHE_STORE', 'array'),
      'stores': <String, dynamic>{
        'array': <String, dynamic>{
          'driver': 'array',
          'serialize': false,
        },
        'database': <String, dynamic>{
          'driver': 'database',
          'connection': Env.get('DB_CACHE_CONNECTION'),
          'table': Env.getString('DB_CACHE_TABLE', 'cache'),
          'lock_connection': Env.get('DB_CACHE_LOCK_CONNECTION'),
          'lock_table': Env.get('DB_CACHE_LOCK_TABLE'),
        },
        'file': <String, dynamic>{
          'driver': 'file',
          'path': p.join(basePath, 'storage', 'framework', 'cache', 'data'),
          'lock_path': p.join(basePath, 'storage', 'framework', 'cache', 'locks'),
        },
        'redis': <String, dynamic>{
          'driver': 'redis',
          'connection': Env.getString('REDIS_CACHE_CONNECTION', 'cache'),
          'lock_connection': Env.getString('REDIS_CACHE_LOCK_CONNECTION', 'default'),
        },
      },
      'prefix': Env.getString(
        'CACHE_PREFIX',
        '${Str.slug(Env.getString('APP_NAME', 'laravel'))}-cache-',
      ),
      'serializable_classes': false,
    };
