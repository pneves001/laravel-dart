import '../illuminate/support/support.dart';

/// Queue configuration matching `config/queue.php`.
Map<String, dynamic> queueConfig() => {
      'default': Env.getString('QUEUE_CONNECTION', 'sync'),
      'connections': <String, dynamic>{
        'sync': <String, dynamic>{
          'driver': 'sync',
        },
        'database': <String, dynamic>{
          'driver': 'database',
          'connection': Env.get('DB_QUEUE_CONNECTION'),
          'table': Env.getString('DB_QUEUE_TABLE', 'jobs'),
          'queue': Env.getString('DB_QUEUE', 'default'),
          'retry_after': Env.getInt('DB_QUEUE_RETRY_AFTER', 90),
          'after_commit': false,
        },
        'redis': <String, dynamic>{
          'driver': 'redis',
          'connection': Env.getString('REDIS_QUEUE_CONNECTION', 'default'),
          'queue': Env.getString('REDIS_QUEUE', 'default'),
          'retry_after': Env.getInt('REDIS_QUEUE_RETRY_AFTER', 90),
          'after_commit': false,
        },
      },
      'batching': <String, dynamic>{
        'database': Env.getString('DB_CONNECTION', 'sqlite'),
        'table': 'job_batches',
      },
      'failed': <String, dynamic>{
        'driver': Env.getString('QUEUE_FAILED_DRIVER', 'database-uuids'),
        'database': Env.getString('DB_CONNECTION', 'sqlite'),
        'table': 'failed_jobs',
      },
    };
