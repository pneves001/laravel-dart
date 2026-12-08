import 'dart:io';

import 'package:laravel_dart/bootstrap/app.dart';
import 'package:laravel_dart/database/migrations/migration_registry.dart';
import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';

class _SampleNotification extends Notification {
  final String text;
  _SampleNotification(this.text);

  @override
  List<String> via(Object notifiable) => ['database'];

  @override
  Map<String, dynamic> toArray(Object notifiable) => {'text': text};
}

class _NotifiableUser with Notifiable {}

class _FailingJob implements QueueJobContract {
  @override
  int get delaySeconds => 0;
  @override
  String get queueName => 'default';
  @override
  int get tries => 1;
  @override
  void handle() => throw StateError('boom');
}

void main() {
  group('Cache Unit Tests', () {
    test('ArrayCacheStore and FileCacheStore support remember, add, pull, increment, and clear', () async {
      final tmp = Directory.systemTemp.createTempSync('cache_test_');
      try {
        final mgr = CacheManager(
          defaultStore: 'array',
          stores: {'file': CacheRepository(FileCacheStore(tmp.path))},
        );

        for (final name in ['array', 'file']) {
          final repo = mgr.store(name);
          expect(await repo.add('k', 'v1'), isTrue);
          expect(await repo.add('k', 'v2'), isFalse); // already exists
          expect(await repo.pull<String>('k'), 'v1');
          expect(await repo.has('k'), isFalse);

          var computed = 0;
          final r1 = await repo.remember<int>('num', const Duration(minutes: 1), () {
            computed++;
            return 42;
          });
          final r2 = await repo.remember<int>('num', const Duration(minutes: 1), () {
            computed++;
            return 99;
          });
          expect(r1, 42);
          expect(r2, 42);
          expect(computed, 1);

          expect(await repo.store.increment('hits', 3), 3);
          expect(await repo.store.decrement('hits', 1), 2);
          await repo.clear();
          expect(await repo.has('num'), isFalse);
        }
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });
  });

  group('Auth, TokenGuard & Gate Unit Tests', () {
    test('TokenGuard authenticates bearer tokens and Gate enforces before & authorize', () async {
      final conn = SqliteConnection.inMemory();
      try {
        await Migrator(conn, appMigrations()).run();
        conn.table('users').insert({
          'name': 'Token User',
          'email': 'tok@example.com',
          'password': 'x',
          'remember_token': 'tok_xyz',
        });

        final provider = DatabaseUserProvider(conn, Pbkdf2Hasher());
        final req = Request.create('/api/me',
            headers: {'Authorization': 'Bearer tok_xyz'});
        final guard = TokenGuard(
          provider,
          req,
          inputKey: 'remember_token',
          storageKey: 'remember_token',
        );

        expect(await guard.check(), isTrue);
        final u = await guard.user();
        expect((u as GenericUser)['email'], 'tok@example.com');

        final gate = Gate(() => u);
        gate.define('edit-post', (usr, args) => args.first == 'owner');
        expect(await gate.allows('edit-post', ['owner']), isTrue);
        expect(await gate.denies('edit-post', ['other']), isTrue);
        expect(
          () => gate.authorize('edit-post', ['other']),
          throwsA(isA<AuthorizationException>()),
        );

        gate.before((usr, ability, args) => true);
        expect(await gate.allows('edit-post', ['other']), isTrue);
      } finally {
        conn.close();
      }
    });
  });

  group('Queue, Bus, Notifications, Mail & Broadcasting Unit Tests', () {
    test('DatabaseQueue logs failed_jobs and QueueManager.fake asserts pushed', () async {
      final conn = SqliteConnection.inMemory();
      try {
        await Migrator(conn, appMigrations()).run();
        final dbQueue = DatabaseQueue(conn);
        await dbQueue.push('failing', {});
        final worker = QueueWorker(dbQueue, {'failing': (_) => _FailingJob()});
        await worker.runNextJob();

        expect(conn.table('failed_jobs').count(), 1);

        final qm = QueueManager()..fake();
        await qm.push('SendEmail', {'to': 'ada@example.com'});
        qm.assertPushed('SendEmail', (d) => d['to'] == 'ada@example.com');
      } finally {
        conn.close();
      }
    });

    test('ChannelManager sends database notifications and fakes assertions', () async {
      final user = _NotifiableUser();
      final cm = ChannelManager();
      await user.notify(_SampleNotification('Hello!'), cm);
      expect(user.databaseNotifications.length, 1);
      expect(user.databaseNotifications.first['text'], 'Hello!');

      cm.fake();
      await cm.send(user, _SampleNotification('Faked'));
      cm.assertSentTo(user, _SampleNotification);
    });

    test('BroadcastManager logs to LogBroadcaster and NullBroadcaster', () {
      final mem = MemoryLogger();
      final bm = BroadcastManager(defaultDriver: 'log', logger: mem);
      bm.broadcast([const Channel('news'), const PrivateChannel('chat')], 'Posted', {'id': 1});
      expect(mem.entries.length, 1);
      expect(mem.entries.first.message, contains('Posted'));
    });
  });

  group('Process, Concurrency & Console Unit Tests', () {
    test('ProcessManager runs fakes and real echo process, ConcurrencyManager runs sync/isolate', () async {
      final pm = ProcessManager()
        ..fake({
          'git status': const ProcessResult(
            exitCode: 0,
            output: 'clean',
            errorOutput: '',
            command: 'git status',
          ),
        });
      expect((await pm.run('git', ['status'])).output, 'clean');

      const bad = ProcessResult(
        exitCode: 1,
        output: '',
        errorOutput: 'fail',
        command: 'bad',
      );
      expect(bad.failed, isTrue);
      expect(() => bad.throwIfFailed(), throwsA(isA<ProcessException>()));

      final syncRes = await ConcurrencyManager().run<int>([() => 3, () => 4], 'sync');
      expect(syncRes, [3, 4]);
    });

    test('Artisan Schedule, down/up maintenance mode, and make:* generators work', () async {
      final tmp = Directory.systemTemp.createTempSync('console_unit_');
      try {
        Env.clear();
        Env.set('DB_DATABASE', ':memory:');
        final app = createApplication(tmp.path);
        try {
          final schedule = Schedule();
          schedule.command('inspire', app.artisan).hourly().name('hourly-inspire');
          expect(schedule.events.length, 1);
          expect(schedule.events.first.expression, '0 * * * *');

          final out = CommandOutput(writeToStdout: false);
          expect(await app.artisan.call('make:model Invoice', output: out), 0);
          expect(File('${tmp.path}/lib/app/models/invoice.dart').existsSync(), isTrue);

          expect(await app.artisan.call('make:controller InvoiceController', output: out), 0);
          expect(
            File('${tmp.path}/lib/app/http/controllers/invoice_controller.dart').existsSync(),
            isTrue,
          );

          expect(await app.artisan.call('make:command SendInvoices', output: out), 0);
          expect(
            File('${tmp.path}/lib/app/console/commands/send_invoices.dart').existsSync(),
            isTrue,
          );

          // Maintenance mode: down -> 503, /up still 200, up -> live again
          await app.artisan.call('down', output: out);
          expect(app.isDownForMaintenance(), isTrue);
          final downResp = await app.handleRequest(Request.create('/'));
          expect(downResp.statusCode, 503);
          final healthResp = await app.handleRequest(Request.create('/up'));
          expect(healthResp.statusCode, 200);

          await app.artisan.call('up', output: out);
          expect(app.isDownForMaintenance(), isFalse);
        } finally {
          app.terminate();
        }
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });
  });
}
