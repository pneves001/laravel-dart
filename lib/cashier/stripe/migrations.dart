part of '../cashier_stripe.dart';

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
