/// Laravel Cashier (Paddle Billing) ported to Dart.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../illuminate/contracts/contracts.dart';
import '../illuminate/database/database.dart';
import '../illuminate/http/http.dart';
import '../illuminate/support/support.dart';

/// Migration creating Cashier Paddle Billing tables.
class CreateCashierPaddleTablesMigration extends Migration {
  @override
  String get name => '2019_05_03_000002_create_cashier_paddle_tables';

  @override
  Future<void> up(SchemaBuilder schema) async {
    await schema.createAsync('paddle_customers', (table) {
      table.id();
      table.foreignId('billable_id');
      table.string('billable_type');
      table.string('paddle_id').unique();
      table.string('name');
      table.string('email');
      table.timestamp('trial_ends_at').nullable();
      table.timestamps();
      table.index(['billable_id', 'billable_type']);
    });

    await schema.createAsync('paddle_subscriptions', (table) {
      table.id();
      table.foreignId('billable_id');
      table.string('billable_type');
      table.string('type');
      table.string('paddle_id').unique();
      table.string('status');
      table.timestamp('trial_ends_at').nullable();
      table.timestamp('paused_at').nullable();
      table.timestamp('ends_at').nullable();
      table.timestamps();
      table.index(['billable_id', 'billable_type']);
    });

    await schema.createAsync('paddle_subscription_items', (table) {
      table.id();
      table.foreignId('subscription_id').index();
      table.string('product_id');
      table.string('price_id');
      table.string('status');
      table.integer('quantity');
      table.timestamps();
    });

    await schema.createAsync('paddle_transactions', (table) {
      table.id();
      table.foreignId('billable_id');
      table.string('billable_type');
      table.string('paddle_id').unique();
      table.string('paddle_subscription_id').nullable().index();
      table.string('status');
      table.string('total');
      table.string('tax');
      table.string('currency', 3);
      table.timestamp('billed_at');
      table.timestamps();
    });
  }

  @override
  Future<void> down(SchemaBuilder schema) async {
    await schema.dropIfExistsAsync('paddle_transactions');
    await schema.dropIfExistsAsync('paddle_subscription_items');
    await schema.dropIfExistsAsync('paddle_subscriptions');
    await schema.dropIfExistsAsync('paddle_customers');
  }
}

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

/// Persisted Paddle Subscription (`Laravel\Paddle\Subscription`).
class PaddleSubscription {
  final int id;
  final int billableId;
  final String type;
  final String paddleId;
  final String status;
  final DateTime? trialEndsAt;
  final DateTime? pausedAt;
  final DateTime? endsAt;

  const PaddleSubscription({
    required this.id,
    required this.billableId,
    required this.type,
    required this.paddleId,
    required this.status,
    this.trialEndsAt,
    this.pausedAt,
    this.endsAt,
  });

  factory PaddleSubscription.fromRow(Map<String, dynamic> row) =>
      PaddleSubscription(
        id: (row['id'] as num).toInt(),
        billableId: (row['billable_id'] as num).toInt(),
        type: row['type'] as String,
        paddleId: row['paddle_id'] as String,
        status: row['status'] as String,
        trialEndsAt: row['trial_ends_at'] != null
            ? DateTime.tryParse(row['trial_ends_at'].toString())
            : null,
        pausedAt: row['paused_at'] != null
            ? DateTime.tryParse(row['paused_at'].toString())
            : null,
        endsAt: row['ends_at'] != null
            ? DateTime.tryParse(row['ends_at'].toString())
            : null,
      );

  bool valid() => active() || onTrial() || onGracePeriod();
  bool active() => status == 'active' || status == 'trialing';
  bool paused() => status == 'paused' || pausedAt != null;
  bool onTrial() =>
      status == 'trialing' &&
      (trialEndsAt == null || trialEndsAt!.isAfter(DateTime.now()));
  bool canceled() => endsAt != null || status == 'canceled';
  bool cancelled() => canceled();
  bool onGracePeriod() =>
      endsAt != null && endsAt!.isAfter(DateTime.now());
}

/// Billable operations for Paddle (`Laravel\Paddle\Billable`).
class PaddleBillable {
  final DatabaseConnection connection;
  final PaddleClient client;

  PaddleBillable(this.connection, this.client);

  Future<String> createOrGetPaddleCustomerId({
    required int billableId,
    required String email,
    required String name,
    String billableType = 'User',
  }) async {
    final existing = await connection
        .table('paddle_customers')
        .where('billable_id', billableId)
        .where('billable_type', billableType)
        .firstAsync();
    if (existing != null) {
      return existing['paddle_id'] as String;
    }

    final remote = await client.createCustomer(email: email, name: name);
    final data = (remote['data'] as Map<String, dynamic>?) ?? remote;
    final paddleId = data['id']?.toString() ?? 'ctm_${Str.random(14)}';
    final now = DateTime.now().toIso8601String();
    await connection.table('paddle_customers').insertAsync({
      'billable_id': billableId,
      'billable_type': billableType,
      'paddle_id': paddleId,
      'name': name,
      'email': email,
      'created_at': now,
      'updated_at': now,
    });
    return paddleId;
  }

  Future<Map<String, dynamic>> checkout({
    required int billableId,
    required String email,
    required String name,
    required String priceId,
    int quantity = 1,
  }) async {
    final customerId = await createOrGetPaddleCustomerId(
      billableId: billableId,
      email: email,
      name: name,
    );
    return client.createTransaction(
      customerId: customerId,
      priceId: priceId,
      quantity: quantity,
    );
  }

  Future<PaddleSubscription?> subscription(int billableId,
      [String type = 'default']) async {
    final row = await connection
        .table('paddle_subscriptions')
        .where('billable_id', billableId)
        .where('type', type)
        .orderBy('id', 'desc')
        .firstAsync();
    return row == null ? null : PaddleSubscription.fromRow(row);
  }

  Future<bool> subscribed(int billableId, [String type = 'default']) async {
    final sub = await subscription(billableId, type);
    return sub != null && sub.valid();
  }

  Future<PaddleSubscription> pause(int billableId,
      {String type = 'default'}) async {
    final sub = await subscription(billableId, type);
    if (sub == null) throw StateError('Paddle subscription [$type] not found.');
    await client.pauseSubscription(sub.paddleId);
    await connection
        .table('paddle_subscriptions')
        .where('id', sub.id)
        .updateAsync({
      'status': 'paused',
      'paused_at': DateTime.now().toIso8601String(),
    });
    return (await subscription(billableId, type))!;
  }

  Future<PaddleSubscription> resume(int billableId,
      {String type = 'default'}) async {
    final sub = await subscription(billableId, type);
    if (sub == null) throw StateError('Paddle subscription [$type] not found.');
    await client.resumeSubscription(sub.paddleId);
    await connection
        .table('paddle_subscriptions')
        .where('id', sub.id)
        .updateAsync({
      'status': 'active',
      'paused_at': null,
    });
    return (await subscription(billableId, type))!;
  }

  Future<PaddleSubscription> cancel(int billableId,
      {String type = 'default'}) async {
    final sub = await subscription(billableId, type);
    if (sub == null) throw StateError('Paddle subscription [$type] not found.');
    await client.cancelSubscription(sub.paddleId);
    await connection
        .table('paddle_subscriptions')
        .where('id', sub.id)
        .updateAsync({
      'ends_at': DateTime.now().add(const Duration(days: 30)).toIso8601String(),
    });
    return (await subscription(billableId, type))!;
  }

  Future<PaddleSubscription> cancelNow(int billableId,
      {String type = 'default'}) async {
    final sub = await subscription(billableId, type);
    if (sub == null) throw StateError('Paddle subscription [$type] not found.');
    await client.cancelSubscription(sub.paddleId, effectiveFrom: 'immediately');
    await connection
        .table('paddle_subscriptions')
        .where('id', sub.id)
        .updateAsync({
      'status': 'canceled',
      'ends_at': DateTime.now().subtract(const Duration(seconds: 1)).toIso8601String(),
    });
    return (await subscription(billableId, type))!;
  }
}

/// Verifies Paddle Billing `Paddle-Signature: ts=...;h1=...` HMAC-SHA256 webhook headers.
class PaddleWebhookSignature {
  PaddleWebhookSignature._();

  static String sign(String payload, String secret, {int? timestamp}) {
    final ts = timestamp ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final signedPayload = '$ts:$payload';
    final sig = Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode(signedPayload))
        .toString();
    return 'ts=$ts;h1=$sig';
  }

  static bool verify(
    String payload,
    String? header,
    String secret, {
    Duration tolerance = const Duration(seconds: 300),
  }) {
    if (header == null || header.isEmpty) return false;
    int? ts;
    final hashes = <String>[];
    for (final part in header.split(';')) {
      final kv = part.split('=');
      if (kv.length != 2) continue;
      if (kv[0].trim() == 'ts') ts = int.tryParse(kv[1].trim());
      if (kv[0].trim() == 'h1') hashes.add(kv[1].trim());
    }
    if (ts == null || hashes.isEmpty) return false;

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if ((now - ts).abs() > tolerance.inSeconds) return false;

    final expected = Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode('$ts:$payload'))
        .toString();
    return hashes.any((h) => _constantTimeEquals(h, expected));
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
