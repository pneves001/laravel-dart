part of 'console.dart';

/// Closure-based Artisan command (`Artisan::command(...)`).
class ClosureCommand extends Command {
  @override
  final String signature;
  String _purpose = '';
  final FutureOr<dynamic> Function(ClosureCommand cmd) callback;

  ClosureCommand(this.signature, this.callback);

  @override
  String get description => _purpose;

  ClosureCommand purpose(String text) {
    _purpose = text;
    return this;
  }

  @override
  Future<int> handle() async {
    final res = await callback(this);
    return res is int ? res : 0;
  }
}
