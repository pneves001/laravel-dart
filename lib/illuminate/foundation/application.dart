part of 'foundation.dart';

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

  Map<String, dynamic> _defaultConfig() => buildDefaultConfig(basePath);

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
      MaintenanceMode(storagePath('framework/down')).active();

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
