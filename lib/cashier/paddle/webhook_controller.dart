part of '../cashier_paddle.dart';

/// Handles Paddle Billing webhooks and syncs local `paddle_*` tables.
class PaddleWebhookController {
  final DatabaseConnection connection;
  final String? webhookSecret;
  final bool allowUnsigned;

  PaddleWebhookController(
    this.connection, {
    this.webhookSecret,
    this.allowUnsigned = false,
  });

  Future<Response> handle(Request request) async {
    final payload = request.rawBody;
    if (!allowUnsigned) {
      if (webhookSecret == null || webhookSecret!.isEmpty) {
        throw HttpException(500, 'Paddle webhook secret is not configured.');
      }
      final sig = request.header('paddle-signature');
      if (!PaddleWebhookSignature.verify(payload, sig, webhookSecret!)) {
        throw HttpException(403, 'Invalid Paddle webhook signature.');
      }
    }

    final event = jsonDecode(payload) as Map<String, dynamic>;
    final eventType = event['event_type']?.toString() ?? '';
    final data = (event['data'] as Map<String, dynamic>?) ?? const {};
    final now = DateTime.now().toIso8601String();

    switch (eventType) {
      case 'subscription.created':
      case 'subscription.activated':
      case 'subscription.updated':
        final paddleSubId = data['id']?.toString();
        final paddleCustId = data['customer_id']?.toString();
        final status = data['status']?.toString() ?? 'active';
        if (paddleSubId != null) {
          final existing = await connection
              .table('paddle_subscriptions')
              .where('paddle_id', paddleSubId)
              .firstAsync();
          if (existing == null && paddleCustId != null) {
            final cust = await connection
                .table('paddle_customers')
                .where('paddle_id', paddleCustId)
                .firstAsync();
            if (cust != null) {
              await connection.table('paddle_subscriptions').insertAsync({
                'billable_id': cust['billable_id'],
                'billable_type': cust['billable_type'],
                'type': 'default',
                'paddle_id': paddleSubId,
                'status': status,
                'created_at': now,
                'updated_at': now,
              });
            }
          } else if (existing != null) {
            await connection
                .table('paddle_subscriptions')
                .where('paddle_id', paddleSubId)
                .updateAsync({'status': status, 'updated_at': now});
          }
        }
      case 'subscription.paused':
        final paddleSubId = data['id']?.toString();
        if (paddleSubId != null) {
          await connection
              .table('paddle_subscriptions')
              .where('paddle_id', paddleSubId)
              .updateAsync({'status': 'paused', 'paused_at': now});
        }
      case 'subscription.canceled':
        final paddleSubId = data['id']?.toString();
        if (paddleSubId != null) {
          await connection
              .table('paddle_subscriptions')
              .where('paddle_id', paddleSubId)
              .updateAsync({'status': 'canceled', 'ends_at': now});
        }
    }

    return JsonResponse({'received': true, 'event_type': eventType});
  }
}
