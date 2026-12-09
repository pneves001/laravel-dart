part of 'testing.dart';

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
