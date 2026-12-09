part of 'contracts.dart';

/// ShouldQueue marker contract (Illuminate\Contracts\Queue\ShouldQueue).
abstract interface class ShouldQueue {}

/// Queueable job contract.
abstract class QueueJobContract {
  FutureOr<void> handle();
  String get queueName => 'default';
  int get tries => 1;
  int get delaySeconds => 0;
}
