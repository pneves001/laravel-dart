/// Illuminate\Foundation ported to Dart:
/// Application, ApplicationBuilder, Inspiring, HttpKernel, ConsoleKernel, MaintenanceMode,
/// DatabaseSessionHandler, and global Laravel helper functions.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' as shelf_io;

import '../auth/auth.dart';
import '../broadcasting/broadcasting.dart';
import '../bus/bus.dart';
import '../cache/cache.dart';
import '../concurrency/concurrency.dart';
import '../config/repository.dart';
import '../console/console.dart';
import '../container/container.dart';
import '../contracts/contracts.dart';
import '../cookie/cookie.dart';
import '../database/database.dart';
import '../encryption/encrypter.dart';
import '../events/dispatcher.dart';
import '../filesystem/filesystem.dart';
import '../hashing/hashing.dart';
import '../http/http.dart';
import '../image/image.dart';
import '../json_schema/json_schema.dart';
import '../log/log.dart';
import '../mail/mail.dart';
import '../notifications/notifications.dart';
import '../process/process.dart';
import '../queue/queue.dart';
import '../redis/redis.dart';
import '../routing/routing.dart';
import '../session/session.dart';
import '../support/support.dart';
import '../translation/translation.dart';
import '../validation/validation.dart';
import '../../cashier/cashier.dart';
import '../../passport/passport.dart';
import '../../reverb/reverb.dart';
import '../../scout/scout.dart';
import '../../socialite/socialite.dart';
import '../../telescope/telescope.dart';
import '../view/view.dart';

/// Inspiring quotes (`Illuminate\Foundation\Inspiring`).
class Inspiring {
  static const List<String> quotes = [
    'Act only according to that maxim whereby you can, at the same time, will that it should become a universal law. - Immanuel Kant',
    'An unexamined life is not worth living. - Socrates',
    'Be present above all else. - Naval Ravikant',
    'Do what you can, with what you have, where you are. - Theodore Roosevelt',
    'Happiness is not something readymade. It comes from your own actions. - Dalai Lama',
    'He who is contented is rich. - Laozi',
    'I begin to speak only when I am certain what I will say is not better left unsaid. - Cato the Younger',
    'It is quality rather than quantity that matters. - Lucius Annaeus Seneca',
    'Knowing is not enough; we must apply. Being willing is not enough; we must do. - Leonardo da Vinci',
    'Let all your things have their places; let each part of your business have its time. - Benjamin Franklin',
    'No surplus words or unnecessary actions. - Marcus Aurelius',
    'Nothing worth having comes easy. - Theodore Roosevelt',
    'Order your soul. Reduce your wants. - Augustine',
    'Simplicity is an acquired taste. - Katharine Gerould',
    'Simplicity is the consequence of refined emotions. - Jean D\'Alembert',
    'Simplicity is the ultimate sophistication. - Leonardo da Vinci',
    'Simplicity is about subtracting the obvious and adding the meaningful. - John Maeda',
    'Smile, breathe, and go slowly. - Thich Nhat Hanh',
    'The best way to predict the future is to invent it. - Alan Kay',
    'The only way to do great work is to love what you do. - Steve Jobs',
    'Very little is needed to make a happy life. - Marcus Aurelius',
    'Waste no more time arguing what a good man should be, be one. - Marcus Aurelius',
    'Well begun is half done. - Aristotle',
    'When there is no desire, all things are at peace. - Laozi',
  ];

  static String quote([Random? rng]) {
    final r = rng ?? Random();
    return quotes[r.nextInt(quotes.length)];
  }
}

/// Database-backed session handler matching `0001_01_01_000000_create_users_table.php`'s `sessions` table.
class DatabaseSessionHandler implements SessionHandlerContract {
  final DatabaseConnection connection;
  final String table;

  DatabaseSessionHandler(this.connection, {this.table = 'sessions'});

  @override
  bool open(String savePath, String name) => true;

  @override
  bool close() => true;

  @override
  Future<String> read(String sessionId) async {
    final row = await connection.table(table).where('id', sessionId).firstAsync();
    if (row == null) return '';
    return row['payload']?.toString() ?? '';
  }

  @override
  Future<bool> write(String sessionId, String data) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final existing =
        await connection.table(table).where('id', sessionId).firstAsync();
    if (existing == null) {
      await connection.table(table).insertAsync({
        'id': sessionId,
        'user_id': null,
        'ip_address': '127.0.0.1',
        'user_agent': 'laravel-dart',
        'payload': data,
        'last_activity': now,
      });
    } else {
      await connection.table(table).where('id', sessionId).updateAsync({
        'payload': data,
        'last_activity': now,
      });
    }
    return true;
  }

  @override
  Future<bool> destroy(String sessionId) async {
    await connection.table(table).where('id', sessionId).deleteAsync();
    return true;
  }

  @override
  Future<int> gc(int maxLifetime) async {
    final cutoff = (DateTime.now().millisecondsSinceEpoch ~/ 1000) - maxLifetime;
    return connection
        .table(table)
        .where('last_activity', '<', cutoff)
        .deleteAsync();
  }
}

/// Middleware configuration passed to `withMiddleware(...)`.
class MiddlewareConfig {
  final List<dynamic> globalMiddleware = [];
  final Map<String, dynamic> aliases = {};

  void append(dynamic mw) => globalMiddleware.add(mw);
  void prepend(dynamic mw) => globalMiddleware.insert(0, mw);
  void alias(Map<String, dynamic> map) => aliases.addAll(map);
}

/// Exception handling configuration passed to `withExceptions(...)`.
class ExceptionsConfig {
  bool Function(Request request)? jsonWhen;
  final List<void Function(Object error, StackTrace stack)> _reportCallbacks = [];

  void shouldRenderJsonWhen(bool Function(Request request) predicate) {
    jsonWhen = predicate;
  }

  void reportable(void Function(Object error, StackTrace stack) callback) {
    _reportCallbacks.add(callback);
  }

  void report(Object error, StackTrace stack) {
    for (final cb in _reportCallbacks) {
      cb(error, stack);
    }
  }
}

/// Fluent Application Builder (`Application::configure(basePath)->withRouting(...)->create()`).
class ApplicationBuilder {
  final Application app;
  final MiddlewareConfig _middlewareConfig = MiddlewareConfig();
  final ExceptionsConfig _exceptionsConfig = ExceptionsConfig();

  ApplicationBuilder(this.app);

  ApplicationBuilder withRouting({
    void Function(Router router)? web,
    void Function(Router router)? api,
    String apiPrefix = 'api',
    void Function(ConsoleApplication artisan)? commands,
    String? health,
  }) {
    if (health != null) {
      app.router.get(health, (req) {
        return Response(
          '<!DOCTYPE html><html><body style="font-family:sans-serif;padding:2rem;">'
          '<h1>Application up</h1><p>Status: OK</p></body></html>',
          200,
        );
      }).name('health');
    }

    if (web != null) {
      app.router.middleware('web').group(() => web(app.router));
    }
    if (api != null) {
      app.router.prefix(apiPrefix).middleware('api').group(() => api(app.router));
    }
    if (commands != null) {
      commands(app.artisan);
    }
    return this;
  }

  ApplicationBuilder withMiddleware(void Function(MiddlewareConfig middleware) callback) {
    callback(_middlewareConfig);
    _middlewareConfig.aliases.forEach(app.router.aliasMiddleware);
    app.httpKernel.globalMiddleware.addAll(_middlewareConfig.globalMiddleware);
    return this;
  }

  ApplicationBuilder withExceptions(void Function(ExceptionsConfig exceptions) callback) {
    callback(_exceptionsConfig);
    app.exceptionsConfig = _exceptionsConfig;
    return this;
  }

  ApplicationBuilder withProviders(List<ServiceProvider> providers) {
    for (final p in providers) {
      app.register(p);
    }
    return this;
  }

  Application create() {
    app.boot();
    return app;
  }
}

/// HTTP Kernel (`Illuminate\Foundation\Http\Kernel`).
class HttpKernel {
  final Application app;
  final List<dynamic> globalMiddleware = [];

  HttpKernel(this.app);

  Future<Response> handle(Request request) async {
    try {
      // Maintenance mode check
      if (app.isDownForMaintenance() && request.path != 'up') {
        return Response('Service Unavailable', 503);
      }

      if (globalMiddleware.isEmpty) {
        return await app.router.dispatch(request);
      }

      return await _runThroughGlobalMiddleware(request);
    } catch (e, st) {
      return _handleException(request, e, st);
    }
  }

  Future<Response> _runThroughGlobalMiddleware(Request request) async {
    Future<Response> run(int idx, Request req) async {
      if (idx >= globalMiddleware.length) {
        return await app.router.dispatch(req);
      }
      final mw = globalMiddleware[idx];
      dynamic res;
      if (mw is HttpMiddleware) {
        res = await mw.handle(req, (nextReq) => run(idx + 1, nextReq as Request));
      } else if (mw is Function) {
        res = await mw(req, (nextReq) => run(idx + 1, nextReq as Request));
      } else {
        res = await run(idx + 1, req);
      }
      return Router.toResponse(req, res);
    }

    return run(0, request);
  }

  Response _handleException(Request request, Object error, StackTrace stack) {
    app.exceptionsConfig.report(error, stack);
    app.log.error(error.toString(), {'path': request.path});

    final wantsJson = app.exceptionsConfig.jsonWhen?.call(request) ??
        request.expectsJson();

    if (error is ValidationException) {
      if (wantsJson) {
        return JsonResponse(
          {
            'message': error.message,
            'errors': error.errors(),
          },
          error.status,
        );
      }
      return Response(error.message, error.status);
    }

    if (error is HttpException) {
      if (wantsJson) {
        return JsonResponse({'message': error.message}, error.statusCode, error.headers);
      }
      return Response(error.message, error.statusCode, error.headers);
    }

    if (wantsJson) {
      return JsonResponse(
        {
          'message': app.isDebug ? error.toString() : 'Server Error',
        },
        500,
      );
    }
    return Response(
      app.isDebug ? '500 Server Error: $error' : 'Server Error',
      500,
    );
  }

  /// Convert this HttpKernel into a Shelf handler for real TCP HTTP serving.
  shelf.Handler toShelfHandler() {
    final trustProxies = app.config.get<bool>('app.trust_proxies') ?? false;
    return (shelf.Request shelfReq) async {
      final laravelReq = await Request.fromShelf(
        shelfReq,
        trustProxies: trustProxies,
      );
      final laravelResp = await handle(laravelReq);
      return laravelResp.toShelf();
    };
  }
}

/// Laravel Application Container (`Illuminate\Foundation\Application`).
class Application extends Container {
  final String basePath;
  final List<ServiceProvider> _serviceProviders = [];
  bool _booted = false;

  late final ConfigRepository config;
  late final Dispatcher events;
  late final Router router;
  late final UrlGenerator url;
  late final Redirector redirect;
  late final ResponseFactory responseFactory;
  late final Filesystem files;
  late final FilesystemManager storage;
  late final LogManager log;
  late final HashManager hash;
  late final CookieJar cookies;
  late final SessionManager session;
  late final TranslationLoader translationLoader;
  late final Translator translator;
  late final ValidationFactory validation;
  late final ViewFinder viewFinder;
  late final ViewFactory view;
  late final DatabaseManager db;
  late final CacheManager cache;
  late final AuthManager auth;
  late final BusDispatcher bus;
  late final QueueManager queue;
  late final MailManager mail;
  late final ChannelManager notifications;
  late final BroadcastManager broadcast;
  late final ProcessManager process;
  late final ConcurrencyManager concurrency;
  late final RedisManager redis;
  late final ImageManager image;
  late final JsonSchema jsonSchema;
  late final HttpClientManager httpClient;
  late final ConsoleApplication artisan;
  late final HttpKernel httpKernel;
  late final ReverbApp reverbApp;
  late final ReverbServer reverbServer;
  late final PassportService passport;
  late final ScoutEngineManager scout;
  late final SocialiteManager socialite;
  late final TelescopeManager telescope;
  late final StripeBillable stripe;
  late final PaddleBillable paddle;
  ExceptionsConfig exceptionsConfig = ExceptionsConfig();
  Encrypter? encrypter;

  Application(this.basePath, {Map<String, dynamic>? initialConfig}) {
    Container.setInstance(this);
    Facade.setFacadeApplication(this);
    instance<Application>(Application, this);
    instance<Container>('app', this);

    // Load .env if present
    Env.loadFile(p.join(basePath, '.env'));

    config = ConfigRepository(initialConfig ?? _defaultConfig());
    events = Dispatcher();
    files = Filesystem();
    storage = FilesystemManager(
      defaultDisk: 'local',
      disks: {
        'local': LocalFilesystemDisk(p.join(basePath, 'storage', 'app'), files),
        'public':
            LocalFilesystemDisk(p.join(basePath, 'storage', 'app', 'public'), files),
      },
    );

    final logPath = p.join(basePath, 'storage', 'logs', 'laravel.log');
    log = LogManager(
      defaultChannel: config.get<String>('logging.default') ?? 'single',
      channels: {
        'single': SingleFileLogger(logPath),
        'daily': DailyFileLogger(p.join(basePath, 'storage', 'logs')),
        'stack': StackLogger([SingleFileLogger(logPath)]),
      },
    );

    final rounds = config.get<int>('hashing.pbkdf2.rounds') ?? 100000;
    hash = HashManager(rounds: rounds);

    final appKey = config.get<String>('app.key') ?? '';
    if (appKey.isNotEmpty) {
      try {
        encrypter = Encrypter.fromAppKey(appKey);
      } catch (_) {}
    }

    cookies = CookieJar();

    // Database (SQLite, MySQL, MariaDB, PostgreSQL, SQL Server via ConnectionFactory)
    final dbConnections =
        (config.getAny('database.connections') as Map<String, dynamic>?) ??
            const <String, dynamic>{};
    final configuredMap = <String, Map<String, dynamic>>{};
    dbConnections.forEach((k, v) {
      if (v is Map<String, dynamic>) configuredMap[k] = v;
    });
    final defaultConnName = config.get<String>('database.default') ?? 'sqlite';
    db = DatabaseManager(
      defaultConnection: defaultConnName,
      configurations: configuredMap,
    );
    final activeConn = db.connection();
    Model.defaultConnection = activeConn;

    // Session
    session = SessionManager(
      defaultDriver: config.get<String>('session.driver') ?? 'array',
      handlers: {
        'file': FileSessionHandler(p.join(basePath, 'storage', 'framework', 'sessions')),
        'database': DatabaseSessionHandler(activeConn),
      },
    );

    // Cache
    cache = CacheManager(
      defaultStore: config.get<String>('cache.default') ?? 'array',
      stores: {
        'file': CacheRepository(
            FileCacheStore(p.join(basePath, 'storage', 'framework', 'cache'))),
        'database': CacheRepository(DatabaseCacheStore(activeConn)),
      },
    );

    // Translation & Validation
    translationLoader = FileLoader(p.join(basePath, 'lang'));
    translator = Translator(
      translationLoader,
      config.get<String>('app.locale') ?? 'en',
      fallback: config.get<String>('app.fallback_locale') ?? 'en',
    );
    validation = ValidationFactory(
      presenceVerifier: DatabasePresenceVerifier(activeConn),
    );

    // Routing & URLs
    router = Router(events, this);
    url = UrlGenerator(
      router.routes,
      baseUrl: config.get<String>('app.url') ?? 'http://localhost:8000',
    );
    redirect = Redirector(url);
    responseFactory = ResponseFactory();

    // Views
    viewFinder = ViewFinder([p.join(basePath, 'resources', 'views')]);
    view = ViewFactory(
      viewFinder,
      hasNamedRoute: (name) => router.has(name),
      configLookup: (key) => config.getAny(key),
      routeLookup: (name) => url.route(name),
      urlLookup: (path) => url.to(path),
      publicPathLookup: (rel) => publicPath(rel),
      localeLookup: () => getLocale(),
      versionLookup: () => version(),
    );

    // Auth, Bus, Queue, Mail, Notifications, Broadcasting, Process, Concurrency, Redis, Image, JsonSchema, HttpClient
    auth = AuthManager();
    queue = QueueManager(
      defaultConnection: config.get<String>('queue.default') ?? 'sync',
      connections: {'database': DatabaseQueue(activeConn)},
    );
    bus = BusDispatcher(
      queueHandler: (job) => queue.push(job.runtimeType.toString(), const {}, job.queueName),
    );
    mail = MailManager(
      defaultMailer: config.get<String>('mail.default') ?? 'log',
      mailers: {'log': Mailer(LogMailTransport(log))},
    );
    notifications = ChannelManager(mailManager: mail);
    broadcast = BroadcastManager(
      defaultDriver: config.get<String>('broadcasting.default') ?? 'log',
      logger: log,
    );
    final reverbSecret = config.get<String>('reverb.app_secret');
    reverbApp = ReverbApp(
      id: config.get<String>('reverb.app_id') ?? 'laravel',
      key: config.get<String>('reverb.app_key') ?? 'laravel-key',
      secret: (reverbSecret != null && reverbSecret.isNotEmpty)
          ? reverbSecret
          : Str.random(40),
    );
    reverbServer = ReverbServer(
      appProvider: ReverbAppProvider([reverbApp]),
    );
    broadcast.addDriver(
      'reverb',
      ReverbBroadcaster(
        app: reverbApp,
        host: config.get<String>('reverb.host') ?? '127.0.0.1',
        port: int.tryParse(config.getAny('reverb.port')?.toString() ?? '') ?? 8080,
        scheme: config.get<String>('reverb.scheme') ?? 'http',
        localServer: reverbServer,
      ),
    );
    process = ProcessManager();
    concurrency = ConcurrencyManager();
    redis = RedisManager()
      ..addConnection(
        'tcp',
        TcpRedisConnection(
          host: Env.getString('REDIS_HOST', '127.0.0.1'),
          port: Env.getInt('REDIS_PORT', 6379),
          password: Env.get('REDIS_PASSWORD')?.toString(),
          database: Env.getInt('REDIS_DB', 0),
        ),
      );
    image = const ImageManager();
    jsonSchema = const JsonSchema();
    httpClient = HttpClientManager();
    if (appKey.isNotEmpty) {
      Passport.signingSecret = appKey;
    }
    passport = PassportService(
      activeConn,
      hash,
      userProvider: DatabaseUserProvider(activeConn, hash),
    );
    scout = ScoutEngineManager(
      defaultEngine: config.get<String>('scout.driver') ?? 'collection',
    )..addEngine('database', DatabaseScoutEngine(activeConn));
    socialite = SocialiteManager();
    telescope = TelescopeManager()
      ..auth((req) => isLocal() || runningUnitTests() || req.user() != null);
    stripe = StripeBillable(
      activeConn,
      StripeClient(
        secretKey: config.get<String>('cashier.stripe.secret') ?? '',
        http: httpClient,
      ),
    );
    paddle = PaddleBillable(
      activeConn,
      PaddleClient(
        apiKey: config.get<String>('cashier.paddle.api_key') ?? '',
        sandbox: config.get<bool>('cashier.paddle.sandbox') ?? true,
        http: httpClient,
      ),
    );
    artisan = ConsoleApplication(this);
    httpKernel = HttpKernel(this);

    _bindCoreServices();
    _registerMiddlewareGroups();
  }

  static ApplicationBuilder configure({required String basePath}) {
    return ApplicationBuilder(Application(basePath));
  }

  void _bindCoreServices() {
    instance<ConfigRepository>('config', config);
    instance<Dispatcher>('events', events);
    instance<Router>('router', router);
    instance<UrlGenerator>('url', url);
    instance<ViewFactory>('view', view);
    instance<DatabaseManager>('db', db);
    instance<CacheManager>('cache', cache);
    instance<SessionManager>('session', session);
    instance<HashManager>('hash', hash);
    instance<LogManager>('log', log);
    instance<FilesystemManager>('filesystem', storage);
    instance<ValidationFactory>('validator', validation);
    instance<Translator>('translator', translator);
    instance<AuthManager>('auth', auth);
    instance<BusDispatcher>('bus', bus);
    instance<QueueManager>('queue', queue);
    instance<MailManager>('mail', mail);
    instance<ChannelManager>('notifications', notifications);
    instance<BroadcastManager>('broadcast', broadcast);
    instance<ReverbServer>('reverb', reverbServer);
    instance<PassportService>('passport', passport);
    instance<ScoutEngineManager>('scout', scout);
    instance<SocialiteManager>('socialite', socialite);
    instance<TelescopeManager>('telescope', telescope);
    instance<StripeBillable>('cashier.stripe', stripe);
    instance<PaddleBillable>('cashier.paddle', paddle);
    instance<ProcessManager>('process', process);
    instance<ConcurrencyManager>('concurrency', concurrency);
    instance<RedisManager>('redis', redis);
    instance<HttpClientManager>('http', httpClient);
    instance<ConsoleApplication>('artisan', artisan);
    if (encrypter != null) {
      instance<Encrypter>('encrypter', encrypter!);
    }
  }

  void _registerMiddlewareGroups() {
    router.middlewareGroup('web', [
      if (encrypter != null) EncryptCookies(encrypter!),
      SecurityHeadersMiddleware(),
      TrimStrings(),
      ConvertEmptyStringsToNull(),
      StartSession(
        session,
        secure: config.get<bool>('session.secure') ?? false,
      ),
      VerifyCsrfToken(),
    ]);
    router.middlewareGroup('api', [
      SecurityHeadersMiddleware(),
      HandleCors(),
    ]);
  }

  Map<String, dynamic> _defaultConfig() => {
        'app': {
          'name': Env.getString('APP_NAME', 'Laravel'),
          'env': Env.getString('APP_ENV', 'local'),
          'debug': Env.getBool(
            'APP_DEBUG',
            Env.getString('APP_ENV', 'production') == 'local',
          ),
          'trust_proxies': Env.getBool('TRUST_PROXIES', false),
          'url': Env.getString('APP_URL', 'http://localhost:8000'),
          'locale': Env.getString('APP_LOCALE', 'en'),
          'fallback_locale': Env.getString('APP_FALLBACK_LOCALE', 'en'),
          'key': Env.getString('APP_KEY', ''),
          'cipher': 'AES-256-CBC',
        },
        'database': {
          'default': Env.getString('DB_CONNECTION', 'sqlite'),
          'connections': {
            'sqlite': {
              'driver': 'sqlite',
              'url': Env.get('DB_URL'),
              'database': Env.getString(
                  'DB_DATABASE', p.join(basePath, 'database', 'database.sqlite')),
              'foreign_key_constraints': Env.getBool('DB_FOREIGN_KEYS', true),
            },
            'mysql': {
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
            'mariadb': {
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
            'pgsql': {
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
            'sqlsrv': {
              'driver': 'sqlsrv',
              'url': Env.get('DB_URL'),
              'host': Env.getString('DB_HOST', 'localhost'),
              'port': Env.getString('DB_PORT', '1433'),
              'database': Env.getString('DB_DATABASE', 'laravel'),
              'username': Env.getString('DB_USERNAME', 'root'),
              'password': Env.getString('DB_PASSWORD', ''),
              'encrypt': Env.getBool('DB_ENCRYPT', true),
              'trust_server_certificate':
                  Env.getBool('DB_TRUST_SERVER_CERTIFICATE', false),
            },
            'mongodb': {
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
        },
        'session': {
          'driver': Env.getString('SESSION_DRIVER', 'array'),
          'lifetime': Env.getInt('SESSION_LIFETIME', 120),
          'secure': Env.getBool('SESSION_SECURE_COOKIE', false),
        },
        'cache': {
          'default': Env.getString('CACHE_STORE', 'array'),
        },
        'queue': {
          'default': Env.getString('QUEUE_CONNECTION', 'sync'),
        },
        'logging': {
          'default': Env.getString('LOG_CHANNEL', 'single'),
        },
        'mail': {
          'default': Env.getString('MAIL_MAILER', 'log'),
        },
        'broadcasting': {
          'default': Env.getString('BROADCAST_CONNECTION', 'log'),
        },
        'reverb': {
          'app_id': Env.getString('REVERB_APP_ID', 'laravel'),
          'app_key': Env.getString('REVERB_APP_KEY', 'laravel-key'),
          'app_secret': Env.getString('REVERB_APP_SECRET', ''),
          'host': Env.getString('REVERB_HOST', '127.0.0.1'),
          'port': Env.getInt('REVERB_PORT', 8080),
          'scheme': Env.getString('REVERB_SCHEME', 'http'),
        },
        'scout': {
          'driver': Env.getString('SCOUT_DRIVER', 'collection'),
        },
        'cashier': {
          'stripe': {
            'key': Env.getString('STRIPE_KEY', ''),
            'secret': Env.getString('STRIPE_SECRET', ''),
            'webhook_secret': Env.getString('STRIPE_WEBHOOK_SECRET', ''),
          },
          'paddle': {
            'api_key': Env.getString('PADDLE_API_KEY', ''),
            'webhook_secret': Env.getString('PADDLE_WEBHOOK_SECRET', ''),
            'sandbox': Env.getBool('PADDLE_SANDBOX', true),
          },
        },
        'hashing': {
          'bcrypt': {
            'rounds': Env.getInt('BCRYPT_ROUNDS', 12),
          },
          'pbkdf2': {
            'rounds': Env.getInt('PBKDF2_ROUNDS', 100000),
          },
        },
      };

  String path([String sub = '']) => sub.isEmpty ? basePath : p.join(basePath, sub);
  String appPath([String sub = '']) =>
      sub.isEmpty ? p.join(basePath, 'lib', 'app') : p.join(basePath, 'lib', 'app', sub);
  String configPath([String sub = '']) =>
      sub.isEmpty ? p.join(basePath, 'config') : p.join(basePath, 'config', sub);
  String databasePath([String sub = '']) =>
      sub.isEmpty ? p.join(basePath, 'database') : p.join(basePath, 'database', sub);
  String publicPath([String sub = '']) =>
      sub.isEmpty ? p.join(basePath, 'public') : p.join(basePath, 'public', sub);
  String resourcePath([String sub = '']) =>
      sub.isEmpty ? p.join(basePath, 'resources') : p.join(basePath, 'resources', sub);
  String storagePath([String sub = '']) =>
      sub.isEmpty ? p.join(basePath, 'storage') : p.join(basePath, 'storage', sub);

  String getLocale() => translator.getLocale();
  void setLocale(String locale) => translator.setLocale(locale);
  String version() => '13.17.0-dart';
  String environment() => config.get<String>('app.env') ?? 'production';
  bool isLocal() => environment() == 'local';
  bool isProduction() => environment() == 'production';
  bool runningUnitTests() => environment() == 'testing';
  bool get isDebug => config.get<bool>('app.debug') ?? false;

  bool isDownForMaintenance() =>
      File(storagePath('framework/down')).existsSync();

  void register(ServiceProvider provider) {
    provider.setApplication(this);
    provider.register();
    _serviceProviders.add(provider);
    if (_booted) {
      provider.boot();
    }
  }

  void boot() {
    if (_booted) return;
    for (final provider in _serviceProviders) {
      provider.boot();
    }
    _booted = true;
  }

  Future<Response> handleRequest(Request request) => httpKernel.handle(request);

  Future<int> handleCommand(List<String> argv) => artisan.run(argv);

  Future<HttpServer> serve({String host = '127.0.0.1', int port = 8000}) {
    return shelf_io.serve(httpKernel.toShelfHandler(), host, port);
  }

  void terminate() {
    db.closeAll();
  }
}
