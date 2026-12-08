import 'dart:typed_data';

import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';

class _SampleService {
  final String label;
  _SampleService(this.label);
}

class _TestEvent {
  final String payload;
  _TestEvent(this.payload);
}

void main() {
  group('Unit ExampleTest', () {
    test('that true is true', () {
      expect(true, isTrue);
    });
  });

  group('Container & Support', () {
    test('binds singletons, factories, aliases, and contextual bindings', () {
      final c = Container();
      var counter = 0;
      c.bind('counter', (container, params) => ++counter);
      expect(c.make<int>('counter'), 1);
      expect(c.make<int>('counter'), 2);

      c.singleton(_SampleService, (container, params) => _SampleService('one'));
      c.alias(_SampleService, 'sample');
      final a = c.make<_SampleService>('sample');
      final b = c.make<_SampleService>(_SampleService);
      expect(identical(a, b), isTrue);
      expect(a.label, 'one');
    });

    test('Str, Arr, and Collection helpers match Laravel behavior', () {
      expect(Str.studly('laravel_dart_app'), 'LaravelDartApp');
      expect(Str.camel('laravel_dart_app'), 'laravelDartApp');
      expect(Str.snake('LaravelDartApp'), 'laravel_dart_app');
      expect(Str.kebab('LaravelDartApp'), 'laravel-dart-app');
      expect(Str.slug('Hello Laravel 13!'), 'hello-laravel-13');
      expect(Str.plural('user'), 'users');
      expect(Str.plural('category'), 'categories');
      expect(Str.singular('categories'), 'category');
      expect(Str.mask('secret@example.com', '*', 2, 4), 'se****@example.com');

      final map = <String, dynamic>{
        'app': {'name': 'Laravel', 'nested': {'port': 8000}},
      };
      expect(Arr.get(map, 'app.nested.port'), 8000);
      Arr.set(map, 'app.env', 'testing');
      expect(Arr.get(map, 'app.env'), 'testing');
      expect(Arr.has(map, 'app.nested.port'), isTrue);

      final result = collect([1, 2, 3, 4, 5])
          .filter((n) => n.isOdd)
          .mapItems((n, _) => n * 10)
          .sum();
      expect(result, 90);
    });

    test('Conditionable & Macroable work cleanly', () {
      final col = collect([1, 2]).when<Collection<int>>(
        true,
        (self, _) => self.push(3),
      );
      expect(col.all(), [1, 2, 3]);

      final f = Fluent({'x': 1});
      expect(f.get<int>('x'), 1);
    });
  });

  group('Config, Events, Pipeline', () {
    test('ConfigRepository supports dot notation, push, and prepend', () {
      final cfg = ConfigRepository({'items': ['b']});
      cfg.prepend('items', 'a');
      cfg.push('items', 'c');
      expect(cfg.get<List>('items'), ['a', 'b', 'c']);
    });

    test('Events Dispatcher and EventFake work with typed and wildcard events', () {
      final events = Dispatcher();
      final log = <String>[];
      events.listen(_TestEvent, (e) => log.add((e as _TestEvent).payload));
      events.listen('user.*', (payload) => log.add('wild:$payload'));

      events.dispatch(_TestEvent('created'));
      events.dispatch('user.login', 'alice');
      expect(log, ['created', 'wild:alice']);

      final fake = EventFake();
      fake.dispatch(_TestEvent('faked'));
      fake.assertDispatched(_TestEvent);
    });

    test('Pipeline executes middleware in order', () async {
      final output = await Pipeline<List<String>>()
          .send(<String>[])
          .through([
            (List<String> items, Function next) async {
              items.add('before-1');
              final res = await next(items);
              items.add('after-1');
              return res;
            },
            (List<String> items, Function next) async {
              items.add('before-2');
              return await next(items);
            },
          ])
          .then((items) {
            items.add('core');
            return items;
          });
      expect(output, ['before-1', 'before-2', 'core', 'after-1']);
    });
  });

  group('Security & Validation', () {
    test('Encrypter encrypts and decrypts with HMAC integrity verification', () {
      final appKey = Encrypter.generateAppKey();
      final enc = Encrypter.fromAppKey(appKey);
      final cipher = enc.encrypt({'user': 42, 'role': 'admin'});
      final plain = enc.decrypt(cipher) as Map<String, dynamic>;
      expect(plain['user'], 42);
      expect(plain['role'], 'admin');

      expect(() => enc.decrypt('${cipher}tampered'), throwsA(isA<DecryptException>()));
    });

    test('Pbkdf2Hasher hashes, verifies, and checks rehash', () {
      final hasher = Pbkdf2Hasher(defaultRounds: 500);
      final hash = hasher.make('secret-password');
      expect(hasher.check('secret-password', hash), isTrue);
      expect(hasher.check('wrong-password', hash), isFalse);
      expect(hasher.needsRehash(hash, {'rounds': 500}), isFalse);
      expect(hasher.needsRehash(hash, {'rounds': 1000}), isTrue);
    });

    test('Validator validates rules and throws ValidationException on failure', () async {
      final factory = ValidationFactory();
      final valid = await factory.make(
        {'name': 'Ada', 'email': 'ada@example.com', 'age': 30},
        {'name': 'required|string|min:2', 'email': 'required|email', 'age': 'integer|min:18'},
      ).validate();
      expect(valid['email'], 'ada@example.com');

      final bad = factory.make(
        {'name': '', 'email': 'not-an-email'},
        {'name': 'required', 'email': 'required|email'},
      );
      expect(await bad.fails(), isTrue);
      expect(bad.errors().has('email'), isTrue);
      expect(() => bad.validate(), throwsA(isA<ValidationException>()));
    });
  });

  group('Blade, Pagination, JsonSchema, Redis, Concurrency, Image', () {
    test('BladeCompiler evaluates expressions, loops, and conditionals', () {
      final blade = BladeCompiler();
      final out = blade.renderString(
        '<h1>{{ title }}</h1>@if(show)<p>{!! raw !!}</p>@endif<ul>@foreach(items as item)<li>{{ item }}</li>@endforeach</ul>',
        {
          'title': '<Laravel & Dart>',
          'show': true,
          'raw': '<b>OK</b>',
          'items': ['one', 'two'],
        },
      );
      expect(out,
          '<h1>&lt;Laravel &amp; Dart&gt;</h1><p><b>OK</b></p><ul><li>one</li><li>two</li></ul>');
    });

    test('LengthAwarePaginator computes page metadata', () {
      final p = LengthAwarePaginator(['a', 'b'], total: 5, perPage: 2, currentPage: 2);
      expect(p.lastPage, 3);
      expect(p.hasMorePages, isTrue);
      expect(p.from, 3);
      expect(p.to, 4);
      expect(p.nextPageUrl(), '/?page=3');
    });

    test('JsonSchema builds valid JSON schema object', () {
      const schema = JsonSchema();
      final built = schema.object({
        'name': schema.string().min(1).required(),
        'age': schema.integer().min(0),
      }).toSchema();
      expect(built['type'], 'object');
      expect(built['required'], ['name']);
    });

    test('Redis, Concurrency, and ImageManager work', () async {
      final redis = RedisManager().connection();
      redis.set('hits', '1');
      expect(redis.incr('hits', 4), 5);

      final results = await ConcurrencyManager().run<int>([
        () => 1 + 1,
        () => 2 + 2,
      ], 'isolate');
      expect(results, [2, 4]);

      // Minimal PNG IHDR bytes for 120x64
      final png = Uint8List(24)
        ..[0] = 0x89
        ..[1] = 0x50
        ..[2] = 0x4E
        ..[3] = 0x47
        ..[19] = 120
        ..[23] = 64;
      final dims = const ImageManager().inspectBytes(png);
      expect(dims?.width, 120);
      expect(dims?.height, 64);
      expect(dims?.format, 'png');
    });
  });

  group('Multi-Database Grammars & ConnectionFactory', () {
    test('compiles SELECT, INSERT, UPDATE, DELETE across all 5 SQL dialects', () {
      const sqlite = SQLiteGrammar();
      const mysql = MySqlGrammar();
      const mariadb = MariaDbGrammar();
      const pgsql = PostgresGrammar();
      const sqlsrv = SqlServerGrammar();

      final wheres = [(boolean: 'AND', clause: '${sqlite.wrap('active')} = ?')];

      expect(
        sqlite.compileSelect(
          table: 'users',
          columns: ['id', 'email'],
          distinct: false,
          joins: const [],
          wheres: wheres,
          groups: const [],
          orders: const [],
          limit: 10,
          offset: 5,
        ),
        'SELECT "id", "email" FROM "users" WHERE "active" = ? LIMIT 10 OFFSET 5',
      );

      expect(
        mysql.compileSelect(
          table: 'users',
          columns: ['id', 'email'],
          distinct: false,
          joins: const [],
          wheres: [(boolean: 'AND', clause: '${mysql.wrap('active')} = ?')],
          groups: const [],
          orders: const [],
          limit: 10,
        ),
        'SELECT `id`, `email` FROM `users` WHERE `active` = ? LIMIT 10',
      );

      expect(
        mariadb.compileInsert('users', ['name', 'email']),
        'INSERT INTO `users` (`name`, `email`) VALUES (?, ?)',
      );

      expect(
        pgsql.compileSelect(
          table: 'users',
          columns: ['id'],
          distinct: false,
          joins: const [],
          wheres: [
            (boolean: 'AND', clause: '${pgsql.wrap('email')} = ?'),
            (boolean: 'AND', clause: '${pgsql.wrap('active')} = ?'),
          ],
          groups: const [],
          orders: const [],
          limit: 1,
        ),
        'SELECT "id" FROM "users" WHERE "email" = \$1 AND "active" = \$2 LIMIT 1',
      );

      expect(
        sqlsrv.compileSelect(
          table: 'users',
          columns: ['id', 'email'],
          distinct: false,
          joins: const [],
          wheres: [(boolean: 'AND', clause: '${sqlsrv.wrap('active')} = ?')],
          groups: const [],
          orders: ['[id] ASC'],
          limit: 10,
          offset: 20,
        ),
        'SELECT [id], [email] FROM [users] WHERE [active] = ? ORDER BY [id] ASC OFFSET 20 ROWS FETCH NEXT 10 ROWS ONLY',
      );

      expect(
        sqlsrv.compileSelect(
          table: 'users',
          columns: ['id'],
          distinct: false,
          joins: const [],
          wheres: const [],
          groups: const [],
          orders: const [],
          limit: 1,
        ),
        'SELECT TOP (1) [id] FROM [users]',
      );
    });

    test('compiles Blueprint DDL across SQLite, MySQL, MariaDB, Postgres, and SQL Server', () {
      final bp = Blueprint('users')
        ..id()
        ..string('email').unique()
        ..boolean('is_admin').defaultTo(0)
        ..timestamps();
      final specs = bp.columns.map((c) => c.toSpec()).toList();

      expect(
        const SQLiteSchemaGrammar().compileCreate('users', specs, const []),
        contains('INTEGER PRIMARY KEY AUTOINCREMENT'),
      );
      expect(
        const MySqlSchemaGrammar().compileCreate('users', specs, const []),
        contains('BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY'),
      );
      expect(
        const MariaDbSchemaGrammar().compileCreate('users', specs, const []),
        contains('BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY'),
      );
      expect(
        const PostgresSchemaGrammar().compileCreate('users', specs, const []),
        contains('BIGSERIAL PRIMARY KEY'),
      );
      expect(
        const SqlServerSchemaGrammar().compileCreate('users', specs, const []),
        contains('BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY'),
      );
    });

    test('ConnectionFactory instantiates all 5 drivers from config and DB_URL DSNs', () {
      const factory = ConnectionFactory();

      final sqliteConn = factory.make({'driver': 'sqlite', 'database': ':memory:'});
      expect(sqliteConn, isA<SqliteConnection>());
      sqliteConn.close();

      final mysqlConn = factory.make({'driver': 'mysql', 'host': '127.0.0.1', 'database': 'app'});
      expect(mysqlConn, isA<MySqlDatabaseConnection>());
      expect(mysqlConn.queryGrammar, isA<MySqlGrammar>());

      final mariaConn = factory.make({'driver': 'mariadb', 'host': '127.0.0.1', 'database': 'app'});
      expect(mariaConn, isA<MariaDbDatabaseConnection>());
      expect(mariaConn.queryGrammar, isA<MariaDbGrammar>());

      final pgConn = factory.make({'url': 'postgres://pguser:pgpass@db.local:5433/laravel'});
      expect(pgConn, isA<PostgresDatabaseConnection>());
      expect((pgConn as PostgresDatabaseConnection).port, 5433);
      expect(pgConn.username, 'pguser');
      expect(pgConn.databaseName, 'laravel');

      final mssqlConn = factory.make({'url': 'sqlserver://sa:Secret123@mssql.local:1433/laravel'});
      expect(mssqlConn, isA<SqlServerDatabaseConnection>());
      expect((mssqlConn as SqlServerDatabaseConnection).host, 'mssql.local');
      expect(mssqlConn.databaseName, 'laravel');

      final mongoConn = factory.make({'url': 'mongodb://muser:mpass@mongo.local:27017/laravel'}) as MongoDbConnection;
      expect(mongoConn, isA<MongoDbConnection>());
      expect(mongoConn.driverName, 'mongodb');
      expect(mongoConn.buildConnectionUri(), 'mongodb://muser:mpass@mongo.local:27017/laravel');

      final mongoSrv = factory.make({'url': 'mongodb+srv://u:p@cluster0.example.net/app'}) as MongoDbConnection;
      expect(mongoSrv.buildConnectionUri(), 'mongodb+srv://u:p@cluster0.example.net/app');

      final mongoFromHost = factory.make({
        'driver': 'mongodb',
        'host': '127.0.0.1',
        'port': 27017,
        'database': 'shop',
        'username': 'admin',
        'password': 'secret',
        'auth_database': 'admin',
      }) as MongoDbConnection;
      expect(
        mongoFromHost.buildConnectionUri(),
        'mongodb://admin:secret@127.0.0.1:27017/shop?authSource=admin',
      );
    });

    test('MongoQueryBuilder translates Laravel queries into MongoDB MQL specs', () {
      final mongoConn = MongoDbConnection({'driver': 'mongodb', 'database': 'app'});
      final qb = (mongoConn.table('users') as MongoQueryBuilder)
          .select(['id', 'name', 'email'])
          .where('age', '>=', 18)
          .where('name', 'like', '%ada%')
          .whereIn('role', ['admin', 'editor'])
          .orderBy('created_at', 'desc')
          .limit(20)
          .offset(10);

      final spec = qb.toMongoQuery();
      expect(spec.collection, 'users');
      expect(spec.projection, {'_id': 1, 'name': 1, 'email': 1});
      expect(spec.sort, {'created_at': -1});
      expect(spec.limit, 20);
      expect(spec.skip, 10);
      final andList = spec.filter[r'$and'] as List;
      expect(andList[0], {'age': {r'$gte': 18}});
      expect(andList[1], {'name': {r'$regex': '^.*ada.*\$', r'$options': 'i'}});
      expect(andList[2], {'role': {r'$in': ['admin', 'editor']}});
    });
  });
}
