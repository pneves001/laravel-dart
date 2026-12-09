import '../illuminate/support/support.dart';

/// Third-party service credentials matching `config/services.php`.
Map<String, dynamic> servicesConfig() => {
      'postmark': <String, dynamic>{
        'key': Env.get('POSTMARK_API_KEY'),
      },
      'resend': <String, dynamic>{
        'key': Env.get('RESEND_API_KEY'),
      },
      'ses': <String, dynamic>{
        'key': Env.get('AWS_ACCESS_KEY_ID'),
        'secret': Env.get('AWS_SECRET_ACCESS_KEY'),
        'region': Env.getString('AWS_DEFAULT_REGION', 'us-east-1'),
      },
      'slack': <String, dynamic>{
        'notifications': <String, dynamic>{
          'bot_user_oauth_token': Env.get('SLACK_BOT_USER_OAUTH_TOKEN'),
          'channel': Env.get('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        },
      },
    };

/// Laravel Scout search configuration.
Map<String, dynamic> scoutConfig() => {
      'driver': Env.getString('SCOUT_DRIVER', 'collection'),
    };

/// Laravel Cashier billing configuration.
Map<String, dynamic> cashierConfig() => {
      'stripe': <String, dynamic>{
        'key': Env.getString('STRIPE_KEY', ''),
        'secret': Env.getString('STRIPE_SECRET', ''),
        'webhook_secret': Env.getString('STRIPE_WEBHOOK_SECRET', ''),
      },
      'paddle': <String, dynamic>{
        'api_key': Env.getString('PADDLE_API_KEY', ''),
        'webhook_secret': Env.getString('PADDLE_WEBHOOK_SECRET', ''),
        'sandbox': Env.getBool('PADDLE_SANDBOX', true),
      },
    };
