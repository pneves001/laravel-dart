part of '../cashier_stripe.dart';

/// Handles incoming Stripe webhook events and syncs local subscription tables.
class StripeWebhookController {
  final DatabaseConnection connection;
  final String? webhookSecret;
  final bool allowUnsigned;

  StripeWebhookController(
    this.connection, {
    this.webhookSecret,
    this.allowUnsigned = false,
  });

  Future<Response> handle(Request request) async {
    final payload = request.rawBody;
    if (!allowUnsigned) {
      if (webhookSecret == null || webhookSecret!.isEmpty) {
        throw HttpException(500, 'Stripe webhook secret is not configured.');
      }
      final sig = request.header('stripe-signature');
      if (!StripeWebhookSignature.verify(payload, sig, webhookSecret!)) {
        throw HttpException(403, 'Invalid Stripe webhook signature.');
      }
    }

    final event = jsonDecode(payload) as Map<String, dynamic>;
    final type = event['type']?.toString() ?? '';
    final obj = (event['data'] as Map<String, dynamic>?)?['object']
            as Map<String, dynamic>? ??
        const {};

    if (type == 'customer.subscription.updated' ||
        type == 'customer.subscription.deleted') {
      final stripeSubId = obj['id']?.toString();
      final status = obj['status']?.toString();
      if (stripeSubId != null && status != null) {
        await connection
            .table('subscriptions')
            .where('stripe_id', stripeSubId)
            .updateAsync({
          'stripe_status': status,
          if (type == 'customer.subscription.deleted')
            'ends_at': DateTime.now().toIso8601String(),
        });
      }
    }

    return JsonResponse({'received': true, 'type': type});
  }
}
