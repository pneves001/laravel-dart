part of '../cashier_paddle.dart';

/// Paddle Billing v1 REST API client.
class PaddleClient {
  final String apiKey;
  final String baseUrl;
  final HttpClientManager http;

  PaddleClient({
    required this.apiKey,
    bool sandbox = false,
    String? baseUrl,
    HttpClientManager? http,
  })  : baseUrl = baseUrl ??
            (sandbox ? 'https://sandbox-api.paddle.com' : 'https://api.paddle.com'),
        http = http ?? HttpClientManager();

  PendingHttpRequest _req() =>
      http.withToken(apiKey).withHeaders({'Accept': 'application/json'});

  Future<Map<String, dynamic>> createCustomer({
    required String email,
    String? name,
  }) async {
    final resp = await _req().post('$baseUrl/customers', {
      'email': email,
      if (name != null) 'name': name,
    });
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createTransaction({
    required String customerId,
    required String priceId,
    int quantity = 1,
  }) async {
    final resp = await _req().post('$baseUrl/transactions', {
      'customer_id': customerId,
      'items': [
        {'price_id': priceId, 'quantity': quantity},
      ],
    });
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> pauseSubscription(String subscriptionId) async {
    final resp =
        await _req().post('$baseUrl/subscriptions/$subscriptionId/pause', {});
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> resumeSubscription(String subscriptionId) async {
    final resp =
        await _req().post('$baseUrl/subscriptions/$subscriptionId/resume', {});
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> cancelSubscription(
    String subscriptionId, {
    String effectiveFrom = 'next_billing_period',
  }) async {
    final resp =
        await _req().post('$baseUrl/subscriptions/$subscriptionId/cancel', {
      'effective_from': effectiveFrom,
    });
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }
}
