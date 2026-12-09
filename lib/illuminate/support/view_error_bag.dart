part of 'support.dart';

/// Container for named MessageBags matching `Illuminate\Support\ViewErrorBag`.
class ViewErrorBag {
  final Map<String, MessageBag> _bags = {};

  bool hasBag([String key = 'default']) => _bags.containsKey(key);

  MessageBag getBag(String key) => _bags[key] ?? MessageBag();

  void put(String key, MessageBag bag) => _bags[key] = bag;

  bool any() => _bags.values.any((b) => b.any());

  int count() => _bags.values.fold(0, (sum, b) => sum + b.count());

  bool has(String key, [String bag = 'default']) => getBag(bag).has(key);

  String? first(String key, [String bag = 'default']) => getBag(bag).first(key);
}
