part of '../cashier_stripe.dart';

/// Persisted Stripe Subscription (`Laravel\Cashier\Subscription`).
class StripeSubscription {
  final int id;
  final int userId;
  final String type;
  final String stripeId;
  final String stripeStatus;
  final String? stripePrice;
  final int? quantity;
  final DateTime? trialEndsAt;
  final DateTime? endsAt;

  const StripeSubscription({
    required this.id,
    required this.userId,
    required this.type,
    required this.stripeId,
    required this.stripeStatus,
    this.stripePrice,
    this.quantity,
    this.trialEndsAt,
    this.endsAt,
  });

  factory StripeSubscription.fromRow(Map<String, dynamic> row) =>
      StripeSubscription(
        id: (row['id'] as num).toInt(),
        userId: (row['user_id'] as num).toInt(),
        type: row['type'] as String,
        stripeId: row['stripe_id'] as String,
        stripeStatus: row['stripe_status'] as String,
        stripePrice: row['stripe_price']?.toString(),
        quantity: (row['quantity'] as num?)?.toInt(),
        trialEndsAt: row['trial_ends_at'] != null
            ? DateTime.tryParse(row['trial_ends_at'].toString())
            : null,
        endsAt: row['ends_at'] != null
            ? DateTime.tryParse(row['ends_at'].toString())
            : null,
      );

  bool valid() => active() || onTrial() || onGracePeriod();

  bool active() =>
      !ended() &&
      stripeStatus != 'incomplete' &&
      stripeStatus != 'incomplete_expired' &&
      stripeStatus != 'canceled';

  bool onTrial() =>
      trialEndsAt != null && trialEndsAt!.isAfter(DateTime.now());

  bool canceled() => endsAt != null;
  bool cancelled() => canceled();

  bool onGracePeriod() =>
      endsAt != null && endsAt!.isAfter(DateTime.now());

  bool ended() => canceled() && !onGracePeriod();

  bool recurring() => !onTrial() && !canceled();
}

/// Fluent Stripe Subscription Builder (`Laravel\Cashier\SubscriptionBuilder`).
class StripeSubscriptionBuilder {
  final StripeBillable cashier;
  final int userId;
  final String userEmail;
  final String? userName;
  final String type;
  final String priceId;

  int _quantity = 1;
  DateTime? _trialEndsAt;
  String? _coupon;

  StripeSubscriptionBuilder(
    this.cashier, {
    required this.userId,
    required this.userEmail,
    this.userName,
    required this.type,
    required this.priceId,
  });

  StripeSubscriptionBuilder quantity(int qty) {
    _quantity = qty;
    return this;
  }

  StripeSubscriptionBuilder trialDays(int days) {
    _trialEndsAt = DateTime.now().add(Duration(days: days));
    return this;
  }

  StripeSubscriptionBuilder trialUntil(DateTime date) {
    _trialEndsAt = date;
    return this;
  }

  StripeSubscriptionBuilder withCoupon(String coupon) {
    _coupon = coupon;
    return this;
  }

  Future<StripeSubscription> create() async {
    final customerId = await cashier.createOrGetStripeCustomerId(
      userId: userId,
      email: userEmail,
      name: userName,
    );

    final remote = await cashier.client.createSubscription(
      customerId: customerId,
      priceId: priceId,
      quantity: _quantity,
      trialEnd: _trialEndsAt,
      coupon: _coupon,
    );

    final now = DateTime.now().toIso8601String();
    final stripeSubId =
        remote['id']?.toString() ?? 'sub_${Str.random(14)}';
    final status = remote['status']?.toString() ??
        (_trialEndsAt != null ? 'trialing' : 'active');

    final id = await cashier.connection.table('subscriptions').insertAsync({
      'user_id': userId,
      'type': type,
      'stripe_id': stripeSubId,
      'stripe_status': status,
      'stripe_price': priceId,
      'quantity': _quantity,
      'trial_ends_at': _trialEndsAt?.toIso8601String(),
      'ends_at': null,
      'created_at': now,
      'updated_at': now,
    });

    await cashier.connection.table('subscription_items').insertAsync({
      'subscription_id': id,
      'stripe_id': 'si_${Str.random(14)}',
      'stripe_product': remote['product']?.toString() ?? 'prod_default',
      'stripe_price': priceId,
      'quantity': _quantity,
      'created_at': now,
      'updated_at': now,
    });

    final row = await cashier.connection
        .table('subscriptions')
        .where('id', id)
        .firstAsync();
    return StripeSubscription.fromRow(row!);
  }
}
