part of '../cashier_stripe.dart';

/// Stripe REST API Client (`Laravel\Cashier\Cashier`).
class StripeClient {
  final String secretKey;
  final String baseUrl;
  final HttpClientManager http;

  StripeClient({
    required this.secretKey,
    this.baseUrl = 'https://api.stripe.com/v1',
    HttpClientManager? http,
  }) : http = http ?? HttpClientManager();

  PendingHttpRequest _req() =>
      http.withToken(secretKey).withHeaders({'Accept': 'application/json'});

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

  Future<Map<String, dynamic>> createSubscription({
    required String customerId,
    required String priceId,
    int quantity = 1,
    DateTime? trialEnd,
    String? coupon,
  }) async {
    final resp = await _req().post('$baseUrl/subscriptions', {
      'customer': customerId,
      'price': priceId,
      'quantity': quantity,
      if (trialEnd != null)
        'trial_end': trialEnd.millisecondsSinceEpoch ~/ 1000,
      if (coupon != null) 'coupon': coupon,
    });
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateSubscription(
    String subscriptionId,
    Map<String, dynamic> params,
  ) async {
    final resp =
        await _req().post('$baseUrl/subscriptions/$subscriptionId', params);
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> cancelSubscription(String subscriptionId) async {
    final resp =
        await _req().delete('$baseUrl/subscriptions/$subscriptionId');
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createPaymentIntent({
    required int amount,
    required String currency,
    String? customerId,
    String? paymentMethod,
  }) async {
    final resp = await _req().post('$baseUrl/payment_intents', {
      'amount': amount,
      'currency': currency,
      if (customerId != null) 'customer': customerId,
      if (paymentMethod != null) 'payment_method': paymentMethod,
      'confirm': true,
    });
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createCheckoutSession({
    required String customerId,
    required String priceId,
    required String successUrl,
    required String cancelUrl,
    String mode = 'subscription',
  }) async {
    final resp = await _req().post('$baseUrl/checkout/sessions', {
      'customer': customerId,
      'mode': mode,
      'price': priceId,
      'success_url': successUrl,
      'cancel_url': cancelUrl,
    });
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }
}
