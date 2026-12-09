part of 'testing.dart';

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
