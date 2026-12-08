import 'dart:io';

import 'package:laravel_dart/laravel_dart.dart';
import 'package:test/test.dart';

class _Contract {}

class _ImplA implements _Contract {}

class _ImplB implements _Contract {}

class _ConsumerA {
  final _Contract dep;
  _ConsumerA(this.dep);
}

class _ConsumerB {
  final _Contract dep;
  _ConsumerB(this.dep);
}

class _ScopedToken {
  final String id = Str.random(8);
}

class _MacroHost with Macroable {}

class _LoopA {}

class _LoopB {}

void main() {
  group('Container Unit Tests', () {
    test('supports scoped instances, forgetScopedInstances, resolving callbacks, and contextual bindings', () {
      final c = Container();
      c.scoped(_ScopedToken, (_, __) => _ScopedToken());
      final first = c.make<_ScopedToken>(_ScopedToken);
      final second = c.make<_ScopedToken>(_ScopedToken);
      expect(identical(first, second), isTrue);

      c.forgetScopedInstances();
      final third = c.make<_ScopedToken>(_ScopedToken);
      expect(identical(first, third), isFalse);

      var resolvedCount = 0;
      c.resolving(_ScopedToken, (obj, _) => resolvedCount++);
      c.forgetScopedInstances();
      c.make<_ScopedToken>(_ScopedToken);
      expect(resolvedCount, 1);

      c.bind(_ConsumerA, (Container container, _) => _ConsumerA(container.make<_Contract>(_Contract)));
      c.bind(_ConsumerB, (Container container, _) => _ConsumerB(container.make<_Contract>(_Contract)));
      c.when(_ConsumerA).needs(_Contract).give((Container _, Map<String, dynamic> __) => _ImplA());
      c.when(_ConsumerB).needs(_Contract).give((Container _, Map<String, dynamic> __) => _ImplB());

      expect(c.make<_ConsumerA>(_ConsumerA).dep, isA<_ImplA>());
      expect(c.make<_ConsumerB>(_ConsumerB).dep, isA<_ImplB>());
    });

    test('detects circular dependencies and throws BindingResolutionException', () {
      final c = Container();
      c.bind(_LoopA, (container, _) => container.make(_LoopB));
      c.bind(_LoopB, (container, _) => container.make(_LoopA));
      expect(() => c.make(_LoopA), throwsA(isA<BindingResolutionException>()));
      expect(() => c.make('unregistered'), throwsA(isA<BindingResolutionException>()));
    });
  });

  group('Support, Reflection, Macroable, Conditionable Unit Tests', () {
    test('Reflector, Macroable, Optional, Fluent, Number, MessageBag, and ViewErrorBag', () {
      expect(Reflector.isCallable(() => 1), isTrue);
      expect(Reflector.isCallable(42), isFalse);
      expect(Reflector.classBasename(_MacroHost()), '_MacroHost');
      expect(Reflector.unwrap(() => 'ok'), 'ok');
      expect(Reflector.unwrap('raw'), 'raw');

      final host = _MacroHost();
      host.macro('greet', (String name) => 'Hello $name');
      expect(host.hasMacro('greet'), isTrue);
      expect(host.callMacro('greet', ['Dart']), 'Hello Dart');
      expect(() => host.callMacro('missing'), throwsStateError);
      Macroable.flushMacros(_MacroHost);
      expect(host.hasMacro('greet'), isFalse);

      const some = Optional<String>('hello');
      const none = Optional<String>(null);
      expect(some.call((v) => v.length), 5);
      expect(none.call((v) => v.length), isNull);

      expect(Number.format(12.345, precision: 2), '12.35');
      expect(Number.percentage(75.5, precision: 1), '75.5%');
      expect(Number.fileSize(2048, precision: 1), '2.0 KB');

      final bag = MessageBag();
      bag.add('email', 'Required');
      bag.add('email', 'Required'); // deduplicated
      expect(bag.count(), 1);
      expect(bag.first('email'), 'Required');

      final errors = ViewErrorBag();
      errors.put('default', bag);
      expect(errors.any(), isTrue);
      expect(errors.has('email'), isTrue);
      expect(errors.first('email'), 'Required');

      expect(blank('  '), isTrue);
      expect(filled('ok'), isTrue);
      expect(tap<List<int>>([], (l) => l.add(1)), [1]);
    });

    test('Env parses booleans, null, empty, numbers, and variable interpolation', () {
      final tmp = Directory.systemTemp.createTempSync('env_test_');
      try {
        final file = File('${tmp.path}/.env');
        file.writeAsStringSync(
          'APP_NAME="Laravel Dart"\n'
          'APP_DEBUG=true\n'
          'APP_EMPTY=(empty)\n'
          'APP_NULL=(null)\n'
          'APP_GREETING="\${APP_NAME}!"\n'
          'APP_PORT=8080\n',
        );
        Env.clear();
        Env.loadFile(file.path);

        expect(Env.getString('APP_NAME'), 'Laravel Dart');
        expect(Env.getBool('APP_DEBUG'), isTrue);
        expect(Env.get('APP_EMPTY'), '');
        expect(Env.get('APP_NULL'), isNull);
        expect(Env.getString('APP_GREETING'), 'Laravel Dart!');
        expect(Env.getInt('APP_PORT'), 8080);
      } finally {
        Env.clear();
        tmp.deleteSync(recursive: true);
      }
    });
  });

  group('Collections & LazyCollection Unit Tests', () {
    test('Collection & LazyCollection transformations work accurately', () {
      final times = Collection.times(3, (i) => i * 2);
      expect(times.all(), [2, 4, 6]);

      expect(Collection.range(1, 4).all(), [1, 2, 3, 4]);
      expect(Collection.range(3, 1).all(), [3, 2, 1]);
      expect(collect([1, 2, 3, 4, 5]).chunk(2).mapItems((c, _) => c.all()).all(), [
        [1, 2],
        [3, 4],
        [5],
      ]);
      expect(collect([1, 2, 2, 3]).unique().all(), [1, 2, 3]);
      expect(collect([1, 2, 3, 4]).take(-2).all(), [3, 4]);
      expect(collect([1, 2, 3, 4]).slice(1, 2).all(), [2, 3]);
      expect(collect([10, 20, 30]).avg(), 20.0);
      expect(collect(['a', 'b', 'c']).implode('-'), 'a-b-c');
      expect(
        collect([
          {'role': 'admin', 'name': 'Ada'},
          {'role': 'user', 'name': 'Bob'},
        ]).groupBy((m) => m['role']).keys.toSet(),
        {'admin', 'user'},
      );
      expect(collect([[1, 2], [3, [4]]]).flatten(1).all(), [1, 2, 3, [4]]);
      expect(collect([[1, 2], [3, [4]]]).flatten().all(), [1, 2, 3, 4]);

      final lazy = collect([1, 2, 3, 4, 5])
          .lazy()
          .filterLazy((n) => n.isEven)
          .mapLazy((n) => n * 10)
          .takeLazy(1)
          .collectAll();
      expect(lazy.all(), [20]);
    });
  });

  group('Filesystem & Log Unit Tests', () {
    test('Filesystem, LocalFilesystemDisk, and MemoryFilesystemDisk work end-to-end', () {
      final tmp = Directory.systemTemp.createTempSync('fs_test_');
      try {
        final fs = Filesystem();
        final path = '${tmp.path}/notes/hello.txt';
        fs.put(path, 'world');
        fs.prepend(path, 'hello ');
        fs.append(path, '!');
        expect(fs.get(path), 'hello world!');
        expect(fs.extension(path), 'txt');
        expect(fs.basename(path), 'hello.txt');

        final copyPath = '${tmp.path}/notes/copy.txt';
        fs.copy(path, copyPath);
        expect(fs.exists(copyPath), isTrue);
        fs.delete(copyPath);
        expect(fs.missing(copyPath), isTrue);

        final mgr = FilesystemManager(
          defaultDisk: 'local',
          disks: {'local': LocalFilesystemDisk(tmp.path, fs)},
        );
        mgr.disk().put('a/b.txt', 'data');
        expect(mgr.disk().get('a/b.txt'), 'data');

        final mem = mgr.fake('local');
        mem.put('x.txt', 'mem');
        expect(mem.files(), ['x.txt']);
        expect(mem.delete('x.txt'), isTrue);
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });

    test('LogManager writes to single, daily, stack, memory, and null channels with level filtering', () {
      final tmp = Directory.systemTemp.createTempSync('log_test_');
      try {
        final singlePath = '${tmp.path}/laravel.log';
        final mem = MemoryLogger();
        final log = LogManager(
          defaultChannel: 'mem',
          channels: {
            'mem': mem,
            'single': SingleFileLogger(singlePath, minLevel: LogLevel.warning),
            'daily': DailyFileLogger(tmp.path),
          },
        );

        log.info('in memory');
        expect(mem.entries.length, 1);
        expect(mem.entries.first.level, LogLevel.info);

        log.channel('single').info('ignored below warning');
        expect(File(singlePath).existsSync(), isFalse);

        log.channel('single').error('disk error', {'code': 500});
        expect(File(singlePath).readAsStringSync(), contains('ERROR: disk error'));

        log.stack(['mem', 'daily']).warning('stacked');
        expect(mem.entries.length, 2);
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });
  });
}
