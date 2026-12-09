part of 'contracts.dart';

/// Pipeline contract (Illuminate\Contracts\Pipeline\Pipeline).
abstract class PipelineContract<T> {
  PipelineContract<T> send(T passable);
  PipelineContract<T> through(List<dynamic> pipes);
  PipelineContract<T> via(String method);
  FutureOr<R> then<R>(FutureOr<R> Function(T passable) destination);
}
