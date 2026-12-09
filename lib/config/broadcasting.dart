import '../illuminate/support/support.dart';

/// Broadcasting configuration matching `config/broadcasting.php`.
Map<String, dynamic> broadcastingConfig() => {
      'default': Env.getString('BROADCAST_CONNECTION', 'log'),
    };

/// Reverb WebSocket server configuration matching `config/reverb.php`.
Map<String, dynamic> reverbConfig() => {
      'app_id': Env.getString('REVERB_APP_ID', 'laravel'),
      'app_key': Env.getString('REVERB_APP_KEY', 'laravel-key'),
      'app_secret': Env.getString('REVERB_APP_SECRET', ''),
      'host': Env.getString('REVERB_HOST', '127.0.0.1'),
      'port': Env.getInt('REVERB_PORT', 8080),
      'scheme': Env.getString('REVERB_SCHEME', 'http'),
    };
