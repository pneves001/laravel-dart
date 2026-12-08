import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';

class _Author extends Model {
  _Author([super.initialAttributes]);

  @override
  String get table => 'authors';

  @override
  List<String> get fillable => const ['name', 'active'];

  @override
  Map<String, String> get casts => const {'active': 'bool'};

  List<_Book> books() => hasMany(_Book.new, 'author_id');
}

class _Book extends Model {
  _Book([super.initialAttributes]);

  @override
  String get table => 'books';

  @override
  List<String> get fillable => const ['author_id', 'title', 'pages'];

  @override
  List<String> get hidden => const ['internal_note'];

  @override
  Map<String, String> get casts => const {'pages': 'int'};

  _Author? author() => belongsTo(_Author.new, 'author_id');
}

class _MigrationOne extends Migration {
  @override
  String get name => '001_authors';
  @override
  void up(SchemaBuilder schema) {
    schema.create('authors', (t) {
      t.id();
      t.string('name');
      t.boolean('active').defaultTo(1);
      t.timestamps();
    });
  }

  @override
  void down(SchemaBuilder schema) => schema.dropIfExists('authors');
}

class _MigrationTwo extends Migration {
  @override
  String get name => '002_books';
  @override
  void up(SchemaBuilder schema) {
    schema.create('books', (t) {
      t.id();
      t.foreignId('author_id').index();
      t.string('title');
      t.integer('pages');
      t.text('internal_note').nullable();
      t.timestamps();
    });
  }

  @override
  void down(SchemaBuilder schema) => schema.dropIfExists('books');
}

void main() {
  late SqliteConnection conn;

  setUp(() {
    conn = SqliteConnection.inMemory();
    Model.defaultConnection = conn;
  });

  tearDown(() {
    conn.close();
  });

  group('Database Connection, QueryBuilder & Schema Unit Tests', () {
    test('supports transactions (commit & rollback) and query logging', () {
      conn.enableQueryLog();
      conn.schema.create('items', (t) {
        t.id();
        t.string('label');
      });
      expect(conn.getQueryLog(), isNotEmpty);
      conn.flushQueryLog();

      conn.transaction(() {
        conn.table('items').insert({'label': 'committed'});
      });
      expect(conn.table('items').count(), 1);

      expect(
        () => conn.transaction(() {
          conn.table('items').insert({'label': 'rolled_back'});
          throw StateError('abort');
        }),
        throwsStateError,
      );
      expect(conn.table('items').count(), 1);
    });

    test('QueryBuilder handles joins, whereIn, whereNull, update, delete, paginate, and truncate', () async {
      await Migrator(conn, [_MigrationOne(), _MigrationTwo()]).run();

      final a1 = conn.table('authors').insert({'name': 'Ada', 'active': 1});
      final a2 = conn.table('authors').insert({'name': 'Bob', 'active': 0});
      conn.table('books').insert({'author_id': a1, 'title': 'Notes', 'pages': 120});
      conn.table('books').insert({'author_id': a1, 'title': 'Engine', 'pages': 240});
      conn.table('books').insert({'author_id': a2, 'title': 'Draft', 'pages': 50});

      final joined = conn
          .table('books')
          .select(['books.title', 'authors.name'])
          .join('authors', 'books.author_id', '=', 'authors.id')
          .whereIn('books.author_id', [a1])
          .whereNull('books.internal_note')
          .orderBy('books.pages', 'desc')
          .get();
      expect(joined.count(), 2);
      expect(joined.first['title'], 'Engine');

      final paged = conn.table('books').orderBy('id').paginate(perPage: 2, page: 2);
      expect(paged.total, 3);
      expect(paged.items.length, 1);

      expect(conn.table('books').where('title', 'Draft').update({'pages': 60}), 1);
      expect(conn.table('books').where('title', 'Draft').delete(), 1);
      expect(conn.table('books').count(), 2);

      conn.table('books').truncate();
      expect(conn.table('books').exists(), isFalse);
    });

    test('Migrator handles run, step-by-step rollback, and reset', () async {
      final migrator = Migrator(conn, [_MigrationOne(), _MigrationTwo()]);
      expect(await migrator.run(), ['001_authors', '002_books']);
      expect(conn.schema.hasTable('authors'), isTrue);
      expect(conn.schema.hasColumn('books', 'title'), isTrue);

      expect(await migrator.rollback(), ['001_authors', '002_books'].reversed.toList());
      expect(conn.schema.hasTable('books'), isFalse);

      await migrator.run();
      expect(await migrator.reset(), ['002_books', '001_authors']);
      expect(conn.schema.hasTable('authors'), isFalse);
    });
  });

  group('Eloquent ORM Unit Tests', () {
    test('supports fillable, casts, dirty tracking, hidden, relations, and EloquentBuilder', () async {
      await Migrator(conn, [_MigrationOne(), _MigrationTwo()]).run();

      final author = _Author()
        ..fill({'name': 'Ada', 'active': 1, 'ignored': 'nope'});
      expect(author.attributes.containsKey('ignored'), isFalse);
      expect(author.getAttribute('active'), isTrue);
      expect(author.save(), isTrue);
      expect(author.isDirty, isFalse);

      author['name'] = 'Ada Lovelace';
      expect(author.isDirty, isTrue);
      author.save();

      final book = _Book()
        ..forceFill({
          'author_id': author.id,
          'title': 'Sketch',
          'pages': '99',
          'internal_note': 'secret',
        })
        ..save();
      expect(book.getAttribute('pages'), 99);
      expect(book.toArray().containsKey('internal_note'), isFalse);
      expect(author.books().length, 1);
      expect(book.author()?.attributes['name'], 'Ada Lovelace');

      final found = EloquentBuilder<_Book>(_Book.new).findOrFail(book.id);
      expect(found.attributes['title'], 'Sketch');
      expect(found.deleteModel(), isTrue);
      expect(
        () => EloquentBuilder<_Book>(_Book.new).findOrFail(book.id),
        throwsA(isA<NotFoundHttpException>()),
      );
    });
  });

  group('ConnectionFactory & MongoDB Edge Cases Unit Tests', () {
    test('throws on missing or unsupported drivers and handles MongoQueryBuilder operators', () {
      const factory = ConnectionFactory();
      expect(() => factory.make({}), throwsArgumentError);
      expect(() => factory.make({'driver': 'oracle'}), throwsUnsupportedError);

      final mongoConn = MongoDbConnection({'driver': 'mongodb', 'database': 'test'});
      final qb = (mongoConn.table('logs') as MongoQueryBuilder)
          .orWhere('level', 'error')
          .orWhere('code', '!=', 200);
      final spec = qb.toMongoQuery();
      expect(spec.filter[r'$or'], [
        {'level': 'error'},
        {
          'code': {r'$ne': 200}
        },
      ]);
    });
  });
}
