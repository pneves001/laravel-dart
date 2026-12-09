part of 'telescope.dart';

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
