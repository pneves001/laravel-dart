part of 'telescope.dart';

/// Incoming Telescope entry (`Laravel\Telescope\IncomingEntry`).
class IncomingEntry {
  final String uuid;
  String batchId;
  String? familyHash;
  final String type;
  final Map<String, dynamic> content;
  final List<String> tags;
  final DateTime createdAt;
  bool shouldDisplayOnIndex;

  IncomingEntry({
    String? uuid,
    String? batchId,
    this.familyHash,
    required this.type,
    required this.content,
    List<String>? tags,
    DateTime? createdAt,
    this.shouldDisplayOnIndex = true,
  })  : uuid = uuid ?? Str.uuid(),
        batchId = batchId ?? Str.uuid(),
        tags = tags ?? <String>[],
        createdAt = createdAt ?? DateTime.now();

  IncomingEntry addTags(Iterable<String> newTags) {
    for (final t in newTags) {
      if (!tags.contains(t)) tags.add(t);
    }
    return this;
  }

  Map<String, dynamic> toMap() => {
        'uuid': uuid,
        'batch_id': batchId,
        'family_hash': familyHash,
        'type': type,
        'content': content,
        'tags': tags,
        'created_at': createdAt.toIso8601String(),
      };
}
