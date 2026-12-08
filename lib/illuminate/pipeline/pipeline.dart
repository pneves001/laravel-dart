/// Illuminate\Pipeline ported to Dart.
library;

import 'dart:async';

import '../contracts/contracts.dart';

typedef PipeHandler<T> = FutureOr<dynamic> Function(
  T passable,
  FutureOr<dynamic> Function(T passable) next,
);

/// Middleware/stage pipeline matching `Illuminate\Pipeline\Pipeline`.
class Pipeline<T> implements PipelineContract<T> {
  final ContainerContract? container;
  T? _passable;
  List<dynamic> _pipes = [];
  String _method = 'handle';

  Pipeline([this.container]);

  @override
  Pipeline<T> send(T passable) {
    _passable = passable;
    return this;
  }

  @override
  Pipeline<T> through(List<dynamic> pipes) {
    _pipes = List<dynamic>.from(pipes);
    return this;
  }

  Pipeline<T> pipe(List<dynamic> pipes) {
    _pipes.addAll(pipes);
    return this;
  }

  @override
  Pipeline<T> via(String method) {
    _method = method;
    return this;
  }

  @override
  FutureOr<R> then<R>(FutureOr<R> Function(T passable) destination) async {
    final passable = _passable as T;
    FutureOr<dynamic> Function(T) pipeline = (T p) => destination(p);

    for (final pipe in _pipes.reversed) {
      final next = pipeline;
      pipeline = (T current) => _invokePipe(pipe, current, next);
    }

    final result = await pipeline(passable);
    return result as R;
  }

  FutureOr<T> thenReturn() => then<T>((passable) => passable);

  FutureOr<dynamic> _invokePipe(
    dynamic pipe,
    T passable,
    FutureOr<dynamic> Function(T passable) next,
  ) {
    if (pipe is PipeHandler<T>) {
      return pipe(passable, next);
    }
    if (pipe is Function) {
      return Function.apply(pipe, [passable, next]);
    }
    if (pipe is HttpMiddleware) {
      return pipe.handle(passable, (req) => next(req as T));
    }
    if (pipe is String && container != null) {
      final resolved = container!.make<dynamic>(pipe);
      return _invokePipe(resolved, passable, next);
    }
    if (pipe is Object && _method == 'handle') {
      // Fallback for dynamic middleware objects
      return (pipe as dynamic).handle(passable, next);
    }
    throw StateError('Unsupported pipe type: ${pipe.runtimeType}');
  }
}
