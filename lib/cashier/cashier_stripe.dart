/// Laravel Cashier (Stripe) ported to Dart.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../illuminate/contracts/contracts.dart';
import '../illuminate/database/database.dart';
import '../illuminate/http/http.dart';
import '../illuminate/support/support.dart';

/// Migration creating Cashier Stripe tables (`stripe_customers`, `subscriptions`, `subscription_items`).
class CreateCashierStripeTablesMigration extends Migration {
  @override
  String get name => '2019_05_03_000001_create_cashier_stripe_tables';

  @override
  Future<void> up(SchemaBuilder schema) async {
    await schema.createAsync('stripe_customers', (table) {
      table.id();
      table.foreignId('user_id').unique();
      table.string('stripe_id').unique();
      table.string('pm_type').nullable();
      table.string('pm_last_four', 4).nullable();
      table.timestamp('trial_ends_at').nullable();
      table.timestamps();
    });

    await schema.createAsync('subscriptions', (table) {
      table.id();
      table.foreignId('user_id').index();
      table.string('type');
      table.string('stripe_id').unique();
      table.string('stripe_status');
      table.string('stripe_price').nullable();
      table.integer('quantity').nullable();
      table.timestamp('trial_ends_at').nullable();
      table.timestamp('ends_at').nullable();
      table.timestamps();
      table.index(['user_id', 'stripe_status']);
    });

    await schema.createAsync('subscription_items', (table) {
      table.id();
      table.foreignId('subscription_id').index();
      table.string('stripe_id').unique();
      table.string('stripe_product');
      table.string('stripe_price');
      table.integer('quantity').nullable();
      table.timestamps();
    });
  }

  @override
  Future<void> down(SchemaBuilder schema) async {
    await schema.dropIfExistsAsync('subscription_items');
    await schema.dropIfExistsAsync('subscriptions');
    await schema.dropIfExistsAsync('stripe_customers');
  }
}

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

/// Verifies Stripe `Stripe-Signature` HMAC-SHA256 webhook headers.
class StripeWebhookSignature {
  StripeWebhookSignature._();

  static String sign(String payload, String secret, {int? timestamp}) {
    final ts = timestamp ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final signedPayload = '$ts.$payload';
    final sig = Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode(signedPayload))
        .toString();
    return 't=$ts,v1=$sig';
  }

  static bool verify(
    String payload,
    String? header,
    String secret, {
    Duration tolerance = const Duration(seconds: 300),
  }) {
    if (header == null || header.isEmpty) return false;
    int? timestamp;
    final signatures = <String>[];
    for (final part in header.split(',')) {
      final kv = part.split('=');
      if (kv.length != 2) continue;
      if (kv[0].trim() == 't') timestamp = int.tryParse(kv[1].trim());
      if (kv[0].trim() == 'v1') signatures.add(kv[1].trim());
    }
    if (timestamp == null || signatures.isEmpty) return false;

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if ((now - timestamp).abs() > tolerance.inSeconds) return false;

    final expected = Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode('$timestamp.$payload'))
        .toString();
    return signatures.any((s) => _constantTimeEquals(s, expected));
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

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
