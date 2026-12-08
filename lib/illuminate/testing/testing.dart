/// Illuminate\Testing ported to Dart (TestCase, TestResponse, AssertableJson, Faker, RefreshDatabase).
library;

import 'dart:convert';
import 'dart:math';

import '../contracts/contracts.dart';
import '../database/database.dart';
import '../foundation/foundation.dart';
import '../http/http.dart';

/// Assertion helper around an HTTP [Response] (`Illuminate\Testing\TestResponse`).
class TestResponse {
  final Response baseResponse;

  TestResponse(this.baseResponse);

  int get statusCode => baseResponse.statusCode;
  String get content => baseResponse.body;

  TestResponse assertStatus(int status) {
    if (baseResponse.statusCode != status) {
      throw AssertionError(
        'Expected status code $status but received ${baseResponse.statusCode}. '
        'Body: ${baseResponse.body}',
      );
    }
    return this;
  }

  TestResponse assertOk() => assertStatus(200);
  TestResponse assertCreated() => assertStatus(201);
  TestResponse assertNoContent() => assertStatus(204);
  TestResponse assertUnauthorized() => assertStatus(401);
  TestResponse assertForbidden() => assertStatus(403);
  TestResponse assertNotFound() => assertStatus(404);
  TestResponse assertUnprocessable() => assertStatus(422);

  TestResponse assertRedirect([String? uri]) {
    if (baseResponse.statusCode < 300 || baseResponse.statusCode > 399) {
      throw AssertionError(
          'Response status ${baseResponse.statusCode} is not a redirect.');
    }
    if (uri != null) {
      final loc = baseResponse.headers['location'] ?? '';
      if (!loc.contains(uri)) {
        throw AssertionError(
            'Expected redirect location to contain [$uri], got [$loc].');
      }
    }
    return this;
  }

  TestResponse assertHeader(String headerName, [String? value]) {
    final actual = baseResponse.headers[headerName.toLowerCase()];
    if (actual == null) {
      throw AssertionError('Header [$headerName] not present on response.');
    }
    if (value != null && actual != value) {
      throw AssertionError(
          'Expected header [$headerName] to equal [$value], got [$actual].');
    }
    return this;
  }

  TestResponse assertSee(String value) {
    if (!content.contains(value)) {
      throw AssertionError('Expected response body to contain [$value].');
    }
    return this;
  }

  TestResponse assertDontSee(String value) {
    if (content.contains(value)) {
      throw AssertionError('Expected response body NOT to contain [$value].');
    }
    return this;
  }

  dynamic json([String? key]) {
    final decoded = jsonDecode(content);
    if (key == null) return decoded;
    if (decoded is Map<String, dynamic>) return decoded[key];
    return null;
  }

  TestResponse assertJson(Map<String, dynamic> expected) {
    final decoded = jsonDecode(content) as Map<String, dynamic>;
    expected.forEach((k, v) {
      if (decoded[k] != v) {
        throw AssertionError(
            'Expected JSON key [$k] to equal [$v], got [${decoded[k]}].');
      }
    });
    return this;
  }

  TestResponse assertJsonPath(String key, dynamic expected) {
    final decoded = jsonDecode(content) as Map<String, dynamic>;
    if (decoded[key] != expected) {
      throw AssertionError(
          'Expected JSON path [$key] to equal [$expected], got [${decoded[key]}].');
    }
    return this;
  }
}

/// Lightweight Faker utility matching Laravel's `fake()` helper.
class Faker {
  final Random _rng;
  Faker([int? seed]) : _rng = Random(seed);

  static const _firstNames = [
    'Ada',
    'Alan',
    'Grace',
    'Linus',
    'Margaret',
    'Donald',
    'Barbara',
    'Tim',
  ];
  static const _lastNames = [
    'Lovelace',
    'Turing',
    'Hopper',
    'Torvalds',
    'Hamilton',
    'Knuth',
    'Liskov',
    'Berners-Lee',
  ];

  String name() =>
      '${_firstNames[_rng.nextInt(_firstNames.length)]} ${_lastNames[_rng.nextInt(_lastNames.length)]}';

  String safeEmail() {
    final first = _firstNames[_rng.nextInt(_firstNames.length)].toLowerCase();
    final num = _rng.nextInt(100000);
    return '$first.$num@example.org';
  }

  String sentence([int words = 6]) {
    const vocab = [
      'laravel',
      'dart',
      'framework',
      'clean',
      'elegant',
      'reactive',
      'scalable',
      'builder',
      'schema',
      'router',
    ];
    return '${List.generate(words, (_) => vocab[_rng.nextInt(vocab.length)]).join(' ')}.';
  }

  int numberBetween([int min = 1, int max = 100]) =>
      min + _rng.nextInt(max - min + 1);
}

/// Base Laravel Feature/Unit TestCase (`Illuminate\Foundation\Testing\TestCase`).
class LaravelTestCase {
  late Application app;
  Authenticatable? _actingAsUser;
  final Map<String, String> _defaultHeaders = {};

  LaravelTestCase(this.app);

  LaravelTestCase actingAs(Authenticatable user) {
    _actingAsUser = user;
    return this;
  }

  LaravelTestCase withHeaders(Map<String, String> headers) {
    _defaultHeaders.addAll(headers);
    return this;
  }

  Future<TestResponse> get(String uri,
      {Map<String, String> headers = const {}}) =>
      call('GET', uri, headers: headers);

  Future<TestResponse> getJson(String uri,
          {Map<String, String> headers = const {}}) =>
      get(uri, headers: {'Accept': 'application/json', ...headers});

  Future<TestResponse> post(
    String uri, [
    Map<String, dynamic> data = const {},
    Map<String, String> headers = const {},
  ]) =>
      call('POST', uri, parameters: data, headers: headers);

  Future<TestResponse> postJson(
    String uri, [
    Map<String, dynamic> data = const {},
    Map<String, String> headers = const {},
  ]) =>
      call(
        'POST',
        uri,
        content: jsonEncode(data),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          ...headers,
        },
      );

  Future<TestResponse> putJson(
    String uri, [
    Map<String, dynamic> data = const {},
    Map<String, String> headers = const {},
  ]) =>
      call(
        'PUT',
        uri,
        content: jsonEncode(data),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          ...headers,
        },
      );

  Future<TestResponse> delete(String uri,
          {Map<String, String> headers = const {}}) =>
      call('DELETE', uri, headers: headers);

  Future<TestResponse> call(
    String method,
    String uri, {
    Map<String, dynamic> parameters = const {},
    Map<String, String> cookies = const {},
    Map<String, String> headers = const {},
    String content = '',
  }) async {
    final req = Request.create(
      uri,
      method: method,
      parameters: parameters,
      cookies: cookies,
      headers: {..._defaultHeaders, ...headers},
      content: content,
    );
    if (_actingAsUser != null) {
      req.userResolver = () => _actingAsUser;
    }
    final resp = await app.handleRequest(req);
    return TestResponse(resp);
  }

  Future<void> refreshDatabase(List<Migration> migrations) async {
    final migrator = Migrator(app.db.connection(), migrations);
    await migrator.fresh();
  }
}
