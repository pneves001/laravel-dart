/// Team DTO matching Jetstream/Starter Kit teams.
class LaravelTeam {
  final int id;
  final int ownerId;
  final String name;
  final bool personalTeam;

  const LaravelTeam({
    required this.id,
    required this.ownerId,
    required this.name,
    this.personalTeam = false,
  });

  factory LaravelTeam.fromJson(Map<String, dynamic> json) {
    return LaravelTeam(
      id: (json['id'] as num).toInt(),
      ownerId: (json['user_id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      personalTeam: json['personal_team'] == 1 || json['personal_team'] == true,
    );
  }
}
