part of '../cashier_paddle.dart';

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
