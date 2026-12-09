part of '../telescope.dart';

/// Storage contract for Telescope entries.
abstract class TelescopeStorageRepository {
  FutureOr<void> store(List<IncomingEntry> entries);
  FutureOr<List<Map<String, dynamic>>> get({String? type, int take = 50, String? tag});
  FutureOr<Map<String, dynamic>?> find(String uuid);
  FutureOr<int> prune(DateTime before);
  FutureOr<void> clear();
}

/// In-memory Telescope repository (great for testing / lightweight inspection).
class MemoryTelescopeRepository implements TelescopeStorageRepository {
  final List<IncomingEntry> _entries = [];

  @override
  void store(List<IncomingEntry> entries) {
    _entries.addAll(entries);
  }

  @override
  List<Map<String, dynamic>> get({String? type, int take = 50, String? tag}) {
    final filtered = _entries.reversed.where((e) {
      if (type != null && e.type != type) return false;
      if (tag != null && !e.tags.contains(tag)) return false;
      return true;
    }).take(take);
    return filtered.map((e) => e.toMap()).toList();
  }

  @override
  Map<String, dynamic>? find(String uuid) {
    for (final e in _entries) {
      if (e.uuid == uuid) return e.toMap();
    }
    return null;
  }

  @override
  int prune(DateTime before) {
    final beforeCount = _entries.length;
    _entries.removeWhere((e) => e.createdAt.isBefore(before));
    return beforeCount - _entries.length;
  }

  @override
  void clear() => _entries.clear();
}
