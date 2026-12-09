part of 'support.dart';

/// Validation/status message bag matching `Illuminate\Support\MessageBag`.
class MessageBag implements MessageProviderContract, Arrayable, Jsonable {
  final Map<String, List<String>> _messages = {};

  MessageBag([Map<String, List<String>>? messages]) {
    if (messages != null) {
      messages.forEach((k, v) => _messages[k] = List<String>.from(v));
    }
  }

  void add(String key, String message) {
    final list = _messages.putIfAbsent(key, () => []);
    if (!list.contains(message)) {
      list.add(message);
    }
  }

  bool has(String key) => (_messages[key]?.isNotEmpty ?? false);

  bool any() => _messages.values.any((list) => list.isNotEmpty);

  bool get isEmpty => !any();

  bool get isNotEmpty => any();

  int count() => _messages.values.fold(0, (sum, list) => sum + list.length);

  List<String> get(String key) => List<String>.from(_messages[key] ?? const []);

  String? first([String? key]) {
    if (key != null) {
      final list = _messages[key];
      return (list == null || list.isEmpty) ? null : list.first;
    }
    for (final list in _messages.values) {
      if (list.isNotEmpty) return list.first;
    }
    return null;
  }

  List<String> all() => _messages.values.expand((e) => e).toList();

  List<String> keys() => _messages.keys.toList();

  @override
  Map<String, List<String>> getMessages() =>
      _messages.map((k, v) => MapEntry(k, List<String>.from(v)));

  @override
  Map<String, dynamic> toArray() => getMessages();

  @override
  String toJson() => jsonEncode(_messages);
}
