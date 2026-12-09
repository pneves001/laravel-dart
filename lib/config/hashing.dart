import '../illuminate/support/support.dart';

/// Hashing configuration matching `config/hashing.php`.
Map<String, dynamic> hashingConfig() => {
      'driver': Env.getString('HASH_DRIVER', 'pbkdf2'),
      'bcrypt': <String, dynamic>{
        'rounds': Env.getInt('BCRYPT_ROUNDS', 12),
      },
      'pbkdf2': <String, dynamic>{
        'rounds': Env.getInt('PBKDF2_ROUNDS', 100000),
      },
    };
