part of '../cashier_paddle.dart';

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
