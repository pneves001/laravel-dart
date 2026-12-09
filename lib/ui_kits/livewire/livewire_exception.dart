import '../../illuminate/contracts/contracts.dart';

/// Exception thrown by Livewire snapshot or action verification failures.
class LivewireException extends HttpException {
  LivewireException(super.statusCode, super.message);
}
