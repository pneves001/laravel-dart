part of 'validation.dart';

/// Presence verifier contract for `unique` / `exists` rules.
abstract class PresenceVerifier {
  FutureOr<int> getCount(String collection, String column, dynamic value,
      [dynamic excludeId, String? idColumn]);
}
