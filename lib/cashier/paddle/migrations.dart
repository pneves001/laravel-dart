part of '../cashier_paddle.dart';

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
