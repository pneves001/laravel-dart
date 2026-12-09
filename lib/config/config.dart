/// Application configuration modules mirroring Laravel's `config/` directory.
library;

import 'app.dart';
import 'broadcasting.dart';
import 'cache.dart';
import 'database.dart';
import 'hashing.dart';
import 'logging.dart';
import 'mail.dart';
import 'queue.dart';
import 'services.dart';
import 'session.dart';

export 'app.dart';
export 'broadcasting.dart';
export 'cache.dart';
export 'database.dart';
export 'hashing.dart';
export 'logging.dart';
export 'mail.dart';
export 'queue.dart';
export 'services.dart';
export 'session.dart';

/// Build the default configuration map for [Application].
Map<String, dynamic> buildDefaultConfig(String basePath) => {
      'app': appConfig(),
      'database': databaseConfig(basePath),
      'session': sessionConfig(basePath),
      'cache': cacheConfig(basePath),
      'queue': queueConfig(),
      'logging': loggingConfig(basePath),
      'mail': mailConfig(),
      'broadcasting': broadcastingConfig(),
      'services': servicesConfig(),
      'reverb': reverbConfig(),
      'scout': scoutConfig(),
      'cashier': cashierConfig(),
      'hashing': hashingConfig(),
    };
