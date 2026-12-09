part of 'queue.dart';

/// Encoded queued job payload.
class QueuedJobRecord {
  final int? id;
  final String queue;
  final Map<String, dynamic> payload;
  final int attempts;
  final int availableAt;
  final int createdAt;

  QueuedJobRecord({
    this.id,
    required this.queue,
    required this.payload,
    this.attempts = 0,
    required this.availableAt,
    required this.createdAt,
  });
}

typedef JobDeserializer = QueueJobContract Function(Map<String, dynamic> data);

/// Queue driver contract (`Illuminate\Contracts\Queue\Queue`).
abstract class QueueDriver {
  FutureOr<int?> push(String jobName, Map<String, dynamic> data, [String? queue]);
  FutureOr<int?> later(Duration delay, String jobName, Map<String, dynamic> data,
      [String? queue]);
  FutureOr<QueuedJobRecord?> pop([String? queue]);
  FutureOr<int> size([String? queue]);
}
