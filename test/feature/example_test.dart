import 'dart:io';

import 'package:laravel_dart/app/models/user.dart';
import 'package:laravel_dart/bootstrap/app.dart';
import 'package:laravel_dart/database/migrations/migration_registry.dart';
import 'package:laravel_dart/database/seeders/database_seeder.dart';
import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';

class _GreetingJob implements QueueJobContract, ShouldQueue {
  static final List<String> handled = [];
  final String name;
  _GreetingJob(this.name);

  @override
  String get queueName => 'default';

  @override
  int get tries => 1;

  @override
  int get delaySeconds => 0;

  @override
  void handle() {
    handled.add(name);
  }
}

class _WelcomeMail extends Mailable {
  final String username;
  _WelcomeMail(this.username);

  @override
  String subjectText() => 'Welcome $username';

  @override
  String buildHtml() => '<p>Hello $username</p>';
}

void main() {
  late Directory tempDir;
  late Application app;
  late LaravelTestCase tester;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('laravel_dart_test_');
    // Copy resources/views into tempDir so view('welcome') resolves from tempDir
    final viewsDir = Directory('${tempDir.path}/resources/views')
      ..createSync(recursive: true);
    File('resources/views/welcome.blade.html')
        .copySync('${viewsDir.path}/welcome.blade.html');

    Env.clear();
    Env.set('APP_ENV', 'testing');
    Env.set('APP_KEY', Encrypter.generateAppKey());
    Env.set('DB_DATABASE', ':memory:');
    Env.set('SESSION_DRIVER', 'database');
    Env.set('CACHE_STORE', 'database');
    Env.set('QUEUE_CONNECTION', 'database');

    app = createApplication(tempDir.path);
    tester = LaravelTestCase(app);
    await tester.refreshDatabase(appMigrations());
  });

  tearDown(() {
    app.terminate();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Feature ExampleTest', () {
    test('the application returns a successful response on /', () async {
      final response = await tester.get('/');
      response
          .assertStatus(200)
          .assertSee("Let's get started")
          .assertSee('v13.17.0-dart');
    });

    test('the health endpoint /up returns 200', () async {
      final response = await tester.get('/up');
      response.assertOk().assertSee('Status: OK');
    });

    test('live Shelf HTTP server serves / and /up over TCP', () async {
      final server = await app.serve(host: '127.0.0.1', port: 0);
      try {
        final client = HttpClient();
        final req = await client.get('127.0.0.1', server.port, '/');
        final res = await req.close();
        expect(res.statusCode, 200);
        final body = await res.transform(const SystemEncoding().decoder).join();
        expect(body, contains("Let's get started"));
        client.close();
      } finally {
        await server.close(force: true);
      }
    });

    test('unknown routes return 404 HTML or JSON depending on Accept header', () async {
      (await tester.get('/missing')).assertNotFound();
      (await tester.getJson('/api/missing'))
          .assertNotFound()
          .assertJsonPath('message', 'The route api/missing could not be found.');
    });
  });

  group('Database, Eloquent, Seeder, and Auth Feature Tests', () {
    test('DatabaseSeeder creates Test User and Eloquent User hashes password', () async {
      final seeder = DatabaseSeeder()..db = app.db.connection();
      seeder.run();

      final found = User.query().where('email', 'test@example.com').first();
      expect(found, isNotNull);
      expect(found!.name, 'Test User');
      expect(Hash.check('password', found.getAuthPassword()!), isTrue);
      // Hidden attributes excluded from toArray()
      expect(found.toArray().containsKey('password'), isFalse);
    });

    test('SessionGuard authenticates DatabaseUserProvider and Gate authorizes', () async {
      User.query().create({
        'name': 'Admin User',
        'email': 'admin@example.com',
        'password': 'secret',
      });

      final provider = DatabaseUserProvider(app.db.connection(), app.hash);
      final session = app.session.driver('database');
      await session.start();
      final guard = SessionGuard('web', provider, session);

      expect(await guard.attempt({'email': 'admin@example.com', 'password': 'wrong'}),
          isFalse);
      expect(await guard.attempt({'email': 'admin@example.com', 'password': 'secret'}),
          isTrue);
      expect(await guard.check(), isTrue);

      final currentUser = await guard.user();
      final gate = Gate(() => currentUser);
      gate.define('update-settings', (u, _) => u != null);
      expect(await gate.allows('update-settings'), isTrue);

      await guard.logout();
      expect(await guard.guest(), isTrue);
    });
  });

  group('Cache, Bus, Queue, Mail, and Artisan CLI Feature Tests', () {
    test('DatabaseCacheStore and CacheLock persist to sqlite', () async {
      await Cache.put('greeting', 'hello-dart', const Duration(minutes: 5));
      expect(await Cache.get<String>('greeting'), 'hello-dart');

      final lock = Cache.lock('deploy', 30, 'owner-1');
      expect(await lock.acquire(), isTrue);
      final competing = Cache.lock('deploy', 30, 'owner-2');
      expect(await competing.acquire(), isFalse);
      expect(await lock.release(), isTrue);
      expect(await competing.acquire(), isTrue);
    });

    test('DatabaseQueue and QueueWorker process queued jobs and Bus batches', () async {
      _GreetingJob.handled.clear();
      final dbQueue = app.queue.connection('database');
      await dbQueue.push('greet', {'name': 'Alice'});
      expect(await dbQueue.size(), 1);

      final worker = QueueWorker(dbQueue, {
        'greet': (data) => _GreetingJob(data['name'] as String),
      });
      final ran = await worker.runNextJob();
      expect(ran, isTrue);
      expect(_GreetingJob.handled, ['Alice']);
      expect(await dbQueue.size(), 0);

      final repo = DatabaseBatchRepository(app.db.connection());
      final batch = await app.bus.batch([_GreetingJob('Bob')], name: 'welcome', repository: repo);
      expect(batch.finished, isTrue);
      expect(batch.progress(), 100);
    });

    test('Mail fake records sent Mailable', () async {
      Mail.fake();
      await Mail.to('user@example.com').send(_WelcomeMail('Philip'));
      app.mail.assertSent((m) =>
          m.to.contains('user@example.com') &&
          m.subject == 'Welcome Philip' &&
          m.htmlBody == '<p>Hello Philip</p>');
    });

    test('Application configures all SQL, MongoDB, and TCP Redis connections', () {
      expect(
        app.db.getConfiguredConnections(),
        containsAll(['mariadb', 'mongodb', 'mysql', 'pgsql', 'sqlite', 'sqlsrv']),
      );
      expect(app.db.connection('mysql'), isA<MySqlDatabaseConnection>());
      expect(app.db.connection('mariadb'), isA<MariaDbDatabaseConnection>());
      expect(app.db.connection('pgsql'), isA<PostgresDatabaseConnection>());
      expect(app.db.connection('sqlsrv'), isA<SqlServerDatabaseConnection>());
      expect(app.db.connection('mongodb'), isA<MongoDbConnection>());
      expect(app.db.connection('mongodb').table('users'), isA<MongoQueryBuilder>());
      expect(app.db.connection('mongodb').schema, isA<MongoSchemaBuilder>());
      expect(app.redis.connection('tcp'), isA<TcpRedisConnection>());
    });

    test('Artisan CLI serve handles already-in-use explicit port gracefully', () async {
      final blocker = await ServerSocket.bind('127.0.0.1', 0);
      try {
        final out = CommandOutput(writeToStdout: false);
        final code = await Artisan.call(
          'serve --host=127.0.0.1 --port=${blocker.port}',
          output: out,
        );
        expect(code, 1);
        expect(out.fetch(), contains('Failed to listen on 127.0.0.1:${blocker.port}'));
      } finally {
        await blocker.close();
      }
    });

    test('Artisan CLI executes inspire, route:list, migrate:status, db:seed', () async {
      final out = CommandOutput(writeToStdout: false);
      expect(await Artisan.call('inspire', output: out), 0);
      expect(out.fetch().trim(), isNotEmpty);

      out.clear();
      expect(await Artisan.call('route:list', output: out), 0);
      expect(out.fetch(), contains('/'));
      expect(out.fetch(), contains('up'));

      out.clear();
      expect(await Artisan.call('migrate:status', output: out), 0);
      expect(out.fetch(), contains('[Ran] 0001_01_01_000000_create_users_table'));

      out.clear();
      expect(await Artisan.call('db:seed', output: out), 0);
      expect(User.query().count(), 1);
    });
  });
}
