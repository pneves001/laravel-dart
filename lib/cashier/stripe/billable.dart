part of '../cashier_stripe.dart';

/// Billable operations for Stripe (`Laravel\Cashier\Billable`).
class StripeBillable {
  final DatabaseConnection connection;
  final StripeClient client;

  StripeBillable(this.connection, this.client);

  Future<String> createOrGetStripeCustomerId({
    required int userId,
    required String email,
    String? name,
  }) async {
    final existing = await connection
        .table('stripe_customers')
        .where('user_id', userId)
        .firstAsync();
    if (existing != null) {
      return existing['stripe_id'] as String;
    }

    final remote = await client.createCustomer(email: email, name: name);
    final stripeId = remote['id']?.toString() ?? 'cus_${Str.random(14)}';
    final now = DateTime.now().toIso8601String();
    await connection.table('stripe_customers').insertAsync({
      'user_id': userId,
      'stripe_id': stripeId,
      'created_at': now,
      'updated_at': now,
    });
    return stripeId;
  }

  StripeSubscriptionBuilder newSubscription({
    required int userId,
    required String email,
    String? name,
    String type = 'default',
    required String price,
  }) {
    return StripeSubscriptionBuilder(
      this,
      userId: userId,
      userEmail: email,
      userName: name,
      type: type,
      priceId: price,
    );
  }

  Future<StripeSubscription?> subscription(int userId,
      [String type = 'default']) async {
    final row = await connection
        .table('subscriptions')
        .where('user_id', userId)
        .where('type', type)
        .orderBy('id', 'desc')
        .firstAsync();
    return row == null ? null : StripeSubscription.fromRow(row);
  }

  Future<bool> subscribed(int userId,
      {String type = 'default', String? price}) async {
    final sub = await subscription(userId, type);
    if (sub == null || !sub.valid()) return false;
    if (price != null && sub.stripePrice != price) return false;
    return true;
  }

  Future<StripeSubscription> swap(int userId, String newPrice,
      {String type = 'default'}) async {
    final sub = await subscription(userId, type);
    if (sub == null) throw StateError('Subscription [$type] not found.');
    await client.updateSubscription(sub.stripeId, {'price': newPrice});
    await connection
        .table('subscriptions')
        .where('id', sub.id)
        .updateAsync({'stripe_price': newPrice});
    return (await subscription(userId, type))!;
  }

  Future<StripeSubscription> cancel(int userId,
      {String type = 'default', DateTime? endsAt}) async {
    final sub = await subscription(userId, type);
    if (sub == null) throw StateError('Subscription [$type] not found.');
    final graceEnd = endsAt ?? DateTime.now().add(const Duration(days: 30));
    await client.updateSubscription(
        sub.stripeId, {'cancel_at_period_end': true});
    await connection
        .table('subscriptions')
        .where('id', sub.id)
        .updateAsync({'ends_at': graceEnd.toIso8601String()});
    return (await subscription(userId, type))!;
  }

  Future<StripeSubscription> cancelNow(int userId,
      {String type = 'default'}) async {
    final sub = await subscription(userId, type);
    if (sub == null) throw StateError('Subscription [$type] not found.');
    await client.cancelSubscription(sub.stripeId);
    await connection.table('subscriptions').where('id', sub.id).updateAsync({
      'stripe_status': 'canceled',
      'ends_at': DateTime.now().subtract(const Duration(seconds: 1)).toIso8601String(),
    });
    return (await subscription(userId, type))!;
  }

  Future<StripeSubscription> resume(int userId,
      {String type = 'default'}) async {
    final sub = await subscription(userId, type);
    if (sub == null || !sub.onGracePeriod()) {
      throw StateError('Unable to resume subscription that is not on grace period.');
    }
    await client.updateSubscription(
        sub.stripeId, {'cancel_at_period_end': false});
    await connection.table('subscriptions').where('id', sub.id).updateAsync({
      'ends_at': null,
      'stripe_status': 'active',
    });
    return (await subscription(userId, type))!;
  }

  Future<Map<String, dynamic>> charge({
    required int userId,
    required String email,
    required int amount,
    String currency = 'usd',
    String? paymentMethod,
  }) async {
    final customerId =
        await createOrGetStripeCustomerId(userId: userId, email: email);
    return client.createPaymentIntent(
      amount: amount,
      currency: currency,
      customerId: customerId,
      paymentMethod: paymentMethod,
    );
  }
}
