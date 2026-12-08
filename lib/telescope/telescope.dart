/// Laravel Telescope ported to Dart (Watchers, Entries, DB Storage, Middleware, Dashboard API).
library;

import 'dart:async';
import 'dart:convert';

import '../illuminate/contracts/contracts.dart';
import '../illuminate/database/database.dart';
import '../illuminate/http/http.dart';
import '../illuminate/routing/routing.dart';
import '../illuminate/support/support.dart';

/// Telescope entry type constants (`Laravel\Telescope\EntryType`).
class TelescopeEntryType {
  TelescopeEntryType._();
  static const String request = 'request';
  static const String query = 'query';
  static const String exception = 'exception';
  static const String log = 'log';
  static const String event = 'event';
  static const String job = 'job';
  static const String mail = 'mail';
  static const String cache = 'cache';
  static const String command = 'command';
}

/// Migration creating Telescope storage tables.
class CreateTelescopeEntriesMigration extends Migration {
  @override
  String get name => '2018_08_08_100000_create_telescope_entries_table';

  @override
  Future<void> up(SchemaBuilder schema) async {
    await schema.createAsync('telescope_entries', (table) {
      table.id('sequence');
      table.string('uuid', 36).unique();
      table.string('batch_id', 36).index();
      table.string('family_hash').nullable().index();
      table.boolean('should_display_on_index').defaultTo(1);
      table.string('type', 20).index();
      table.longText('content');
      table.timestamp('created_at').nullable().index();
    });

    await schema.createAsync('telescope_entries_tags', (table) {
      table.string('entry_uuid', 36).index();
      table.string('tag').index();
    });

    await schema.createAsync('telescope_monitoring', (table) {
      table.string('tag').primary();
    });
  }

  @override
  Future<void> down(SchemaBuilder schema) async {
    await schema.dropIfExistsAsync('telescope_entries_tags');
    await schema.dropIfExistsAsync('telescope_entries');
    await schema.dropIfExistsAsync('telescope_monitoring');
  }
}

/// Incoming Telescope entry (`Laravel\Telescope\IncomingEntry`).
class IncomingEntry {
  final String uuid;
  String batchId;
  String? familyHash;
  final String type;
  final Map<String, dynamic> content;
  final List<String> tags;
  final DateTime createdAt;
  bool shouldDisplayOnIndex;

  IncomingEntry({
    String? uuid,
    String? batchId,
    this.familyHash,
    required this.type,
    required this.content,
    List<String>? tags,
    DateTime? createdAt,
    this.shouldDisplayOnIndex = true,
  })  : uuid = uuid ?? Str.uuid(),
        batchId = batchId ?? Str.uuid(),
        tags = tags ?? <String>[],
        createdAt = createdAt ?? DateTime.now();

  IncomingEntry addTags(Iterable<String> newTags) {
    for (final t in newTags) {
      if (!tags.contains(t)) tags.add(t);
    }
    return this;
  }

  Map<String, dynamic> toMap() => {
        'uuid': uuid,
        'batch_id': batchId,
        'family_hash': familyHash,
        'type': type,
        'content': content,
        'tags': tags,
        'created_at': createdAt.toIso8601String(),
      };
}

/// Storage contract for Telescope entries.
abstract class TelescopeStorageRepository {
  FutureOr<void> store(List<IncomingEntry> entries);
  FutureOr<List<Map<String, dynamic>>> get({String? type, int take = 50, String? tag});
  FutureOr<Map<String, dynamic>?> find(String uuid);
  FutureOr<int> prune(DateTime before);
  FutureOr<void> clear();
}

/// In-memory Telescope repository (great for testing / lightweight inspection).
class MemoryTelescopeRepository implements TelescopeStorageRepository {
  final List<IncomingEntry> _entries = [];

  @override
  void store(List<IncomingEntry> entries) {
    _entries.addAll(entries);
  }

  @override
  List<Map<String, dynamic>> get({String? type, int take = 50, String? tag}) {
    final filtered = _entries.reversed.where((e) {
      if (type != null && e.type != type) return false;
      if (tag != null && !e.tags.contains(tag)) return false;
      return true;
    }).take(take);
    return filtered.map((e) => e.toMap()).toList();
  }

  @override
  Map<String, dynamic>? find(String uuid) {
    for (final e in _entries) {
      if (e.uuid == uuid) return e.toMap();
    }
    return null;
  }

  @override
  int prune(DateTime before) {
    final beforeCount = _entries.length;
    _entries.removeWhere((e) => e.createdAt.isBefore(before));
    return beforeCount - _entries.length;
  }

  @override
  void clear() => _entries.clear();
}

/// Database-backed Telescope repository (`Laravel\Telescope\Storage\DatabaseEntriesRepository`).
class DatabaseTelescopeRepository implements TelescopeStorageRepository {
  final DatabaseConnection connection;

  DatabaseTelescopeRepository(this.connection);

  @override
  Future<void> store(List<IncomingEntry> entries) async {
    for (final entry in entries) {
      await connection.table('telescope_entries').insertAsync({
        'uuid': entry.uuid,
        'batch_id': entry.batchId,
        'family_hash': entry.familyHash,
        'should_display_on_index': entry.shouldDisplayOnIndex ? 1 : 0,
        'type': entry.type,
        'content': jsonEncode(entry.content),
        'created_at': entry.createdAt.toIso8601String(),
      });
      for (final tag in entry.tags) {
        await connection.table('telescope_entries_tags').insertAsync({
          'entry_uuid': entry.uuid,
          'tag': tag,
        });
      }
    }
  }

  @override
  Future<List<Map<String, dynamic>>> get({
    String? type,
    int take = 50,
    String? tag,
  }) async {
    final q = connection.table('telescope_entries');
    if (type != null) q.where('type', type);
    q.orderBy('sequence', 'desc').limit(take);
    final rows = (await q.getAsync()).all();
    final out = <Map<String, dynamic>>[];

    for (final row in rows) {
      final uuid = row['uuid'] as String;
      final tagRows = await connection
          .table('telescope_entries_tags')
          .where('entry_uuid', uuid)
          .getAsync();
      final tags = tagRows.map((r) => r['tag'] as String).toList();
      if (tag != null && !tags.contains(tag)) continue;

      out.add({
        'uuid': uuid,
        'batch_id': row['batch_id'],
        'type': row['type'],
        'content': jsonDecode(row['content'] as String),
        'tags': tags,
        'created_at': row['created_at'],
      });
    }
    return out;
  }

  @override
  Future<Map<String, dynamic>?> find(String uuid) async {
    final row = await connection
        .table('telescope_entries')
        .where('uuid', uuid)
        .firstAsync();
    if (row == null) return null;
    final tagRows = await connection
        .table('telescope_entries_tags')
        .where('entry_uuid', uuid)
        .getAsync();
    return {
      'uuid': uuid,
      'batch_id': row['batch_id'],
      'type': row['type'],
      'content': jsonDecode(row['content'] as String),
      'tags': tagRows.map((r) => r['tag'] as String).toList(),
      'created_at': row['created_at'],
    };
  }

  @override
  Future<int> prune(DateTime before) async {
    return connection
        .table('telescope_entries')
        .where('created_at', '<', before.toIso8601String())
        .deleteAsync();
  }

  @override
  Future<void> clear() async {
    await connection.table('telescope_entries_tags').truncateAsync();
    await connection.table('telescope_entries').truncateAsync();
  }
}

/// Laravel Telescope Watcher Manager (`Laravel\Telescope\Telescope`).
class TelescopeManager {
  TelescopeStorageRepository repository;
  bool recording = true;
  String currentBatchId = Str.uuid();
  bool Function(Request request)? authCallback;
  final List<bool Function(IncomingEntry entry)> _filters = [];
  final List<List<String> Function(IncomingEntry entry)> _taggers = [];

  static const Set<String> _redactedHeaders = {
    'authorization',
    'cookie',
    'set-cookie',
    'x-csrf-token',
    'x-xsrf-token',
    'x-api-key',
  };

  static const Set<String> _redactedFields = {
    'password',
    'password_confirmation',
    'current_password',
    '_token',
    'secret',
    'client_secret',
    'api_token',
    'refresh_token',
  };

  TelescopeManager([TelescopeStorageRepository? repository])
      : repository = repository ?? MemoryTelescopeRepository();

  void auth(bool Function(Request request) callback) {
    authCallback = callback;
  }

  void startRecording() => recording = true;
  void stopRecording() => recording = false;
  void startNewBatch() => currentBatchId = Str.uuid();

  void filter(bool Function(IncomingEntry entry) callback) {
    _filters.add(callback);
  }

  void tag(List<String> Function(IncomingEntry entry) callback) {
    _taggers.add(callback);
  }

  Future<void> record(IncomingEntry entry) async {
    if (!recording) return;
    entry.batchId = currentBatchId;
    for (final tagger in _taggers) {
      entry.addTags(tagger(entry));
    }
    for (final f in _filters) {
      if (!f(entry)) return;
    }
    await repository.store([entry]);
  }

  Future<void> recordRequest(Request req, Response resp, int durationMs) {
    final safeHeaders = <String, String>{};
    req.headers.forEach((k, v) {
      safeHeaders[k] = _redactedHeaders.contains(k.toLowerCase()) ? '********' : v;
    });
    final safePayload = <String, dynamic>{};
    req.all().forEach((k, v) {
      safePayload[k] = _redactedFields.contains(k.toLowerCase()) ? '********' : v;
    });

    return record(IncomingEntry(
      type: TelescopeEntryType.request,
      content: {
        'method': req.method,
        'uri': req.path,
        'response_status': resp.statusCode,
        'duration': durationMs,
        'ip_address': req.ip,
        'headers': safeHeaders,
        'payload': safePayload,
      },
    ));
  }

  Future<void> recordQuery(String sql, List<Object?> bindings, double timeMs) {
    return record(IncomingEntry(
      type: TelescopeEntryType.query,
      content: {
        'sql': sql,
        'bindings': bindings,
        'time': timeMs,
      },
    ));
  }

  Future<void> recordException(Object error, [StackTrace? stack]) {
    return record(IncomingEntry(
      type: TelescopeEntryType.exception,
      content: {
        'class': error.runtimeType.toString(),
        'message': error.toString(),
        'trace': stack?.toString() ?? '',
      },
    ));
  }

  Future<void> recordLog(String level, String message,
      [Map<String, dynamic> context = const {}]) {
    return record(IncomingEntry(
      type: TelescopeEntryType.log,
      content: {
        'level': level,
        'message': message,
        'context': context,
      },
    ));
  }

  Future<void> recordEvent(String name, [dynamic payload]) {
    return record(IncomingEntry(
      type: TelescopeEntryType.event,
      content: {'name': name, 'payload': payload?.toString()},
    ));
  }

  Future<void> recordJob(String name, String status, [Map<String, dynamic> data = const {}]) {
    return record(IncomingEntry(
      type: TelescopeEntryType.job,
      content: {'name': name, 'status': status, 'data': data},
    ));
  }

  Future<void> recordMail(String subject, List<String> to) {
    return record(IncomingEntry(
      type: TelescopeEntryType.mail,
      content: {'subject': subject, 'to': to},
    ));
  }

  Future<void> recordCache(String type, String key, [dynamic value]) {
    return record(IncomingEntry(
      type: TelescopeEntryType.cache,
      content: {'type': type, 'key': key, 'value': value},
    ));
  }

  Future<void> recordCommand(String command, int exitCode) {
    return record(IncomingEntry(
      type: TelescopeEntryType.command,
      content: {'command': command, 'exit_code': exitCode},
    ));
  }

  /// Register Telescope dashboard & API routes (`/telescope` and `/telescope/api/...`).
  static void routes(Router router, TelescopeManager telescope,
      {String path = 'telescope'}) {
    void authorize(Request req) {
      final allowed = telescope.authCallback?.call(req) ?? false;
      if (!allowed) {
        throw AuthorizationException('Unauthorized access to Telescope.');
      }
    }

    router.prefix(path).group(() {
      router.get('/', (Request req) {
        authorize(req);
        return Response(
          '<!DOCTYPE html><html><head><title>Laravel Telescope (Dart)</title></head>'
          '<body style="font-family:sans-serif;padding:2rem;">'
          '<h1>Laravel Telescope (Dart)</h1>'
          '<p>API endpoints: <code>/telescope/api/requests</code>, '
          '<code>/telescope/api/queries</code>, <code>/telescope/api/exceptions</code>, '
          '<code>/telescope/api/logs</code>, <code>/telescope/api/jobs</code>, '
          '<code>/telescope/api/mail</code></p></body></html>',
        );
      });

      router.get('/api/{type}', (Request req) async {
        authorize(req);
        final type = req.routeParam('type')!;
        final normalized = _normalizePluralType(type);
        final take = req.integer('take', 50);
        final tag = req.input('tag')?.toString();
        final entries = await telescope.repository.get(
          type: normalized,
          take: take,
          tag: tag,
        );
        return JsonResponse({'entries': entries});
      });

      router.get('/api/entries/{uuid}', (Request req) async {
        authorize(req);
        final uuid = req.routeParam('uuid')!;
        final entry = await telescope.repository.find(uuid);
        if (entry == null) {
          return JsonResponse({'message': 'Entry not found.'}, 404);
        }
        return JsonResponse({'entry': entry});
      });
    });
  }

  static String _normalizePluralType(String plural) {
    switch (plural) {
      case 'requests':
        return TelescopeEntryType.request;
      case 'queries':
        return TelescopeEntryType.query;
      case 'exceptions':
        return TelescopeEntryType.exception;
      case 'logs':
        return TelescopeEntryType.log;
      case 'events':
        return TelescopeEntryType.event;
      case 'jobs':
        return TelescopeEntryType.job;
      case 'commands':
        return TelescopeEntryType.command;
      default:
        return plural;
    }
  }
}

/// HTTP Middleware recording incoming requests into Telescope.
class TelescopeMiddleware implements HttpMiddleware {
  final TelescopeManager telescope;
  TelescopeMiddleware(this.telescope);

  @override
  Future<dynamic> handle(
    dynamic request,
    FutureOr<dynamic> Function(dynamic request) next,
  ) async {
    if (request is! Request) return next(request);
    if (request.path.startsWith('telescope')) {
      return next(request);
    }

    telescope.startNewBatch();
    final sw = Stopwatch()..start();
    try {
      final response = await next(request);
      sw.stop();
      if (response is Response) {
        await telescope.recordRequest(request, response, sw.elapsedMilliseconds);
      }
      return response;
    } catch (e, st) {
      sw.stop();
      await telescope.recordException(e, st);
      rethrow;
    }
  }
}
