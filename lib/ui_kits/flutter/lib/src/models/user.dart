/// Authenticated user DTO returned by Laravel Dart backend endpoints.
class LaravelUser {
  final int id;
  final String name;
  final String email;
  final String? emailVerifiedAt;
  final String appearance;
  final int? currentTeamId;
  final Map<String, dynamic> raw;

  const LaravelUser({
    required this.id,
    required this.name,
    required this.email,
    this.emailVerifiedAt,
    this.appearance = 'system',
    this.currentTeamId,
    this.raw = const {},
  });

  factory LaravelUser.fromJson(Map<String, dynamic> json) {
    return LaravelUser(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      emailVerifiedAt: json['email_verified_at']?.toString(),
      appearance: json['appearance']?.toString() ?? 'system',
      currentTeamId: (json['current_team_id'] as num?)?.toInt(),
      raw: Map<String, dynamic>.from(json),
    );
  }
}
