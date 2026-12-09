/// Personal API token DTO.
class LaravelApiToken {
  final int id;
  final String name;
  final List<String> abilities;
  final String? plainTextToken;
  final String? lastUsedAt;

  const LaravelApiToken({
    required this.id,
    required this.name,
    this.abilities = const ['*'],
    this.plainTextToken,
    this.lastUsedAt,
  });

  factory LaravelApiToken.fromJson(Map<String, dynamic> json) {
    final rawAb = json['abilities'];
    final abilitiesList = rawAb is List
        ? rawAb.map((e) => e.toString()).toList()
        : const <String>['*'];
    return LaravelApiToken(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? '',
      abilities: abilitiesList,
      plainTextToken: json['plainTextToken']?.toString(),
      lastUsedAt: json['last_used_at']?.toString(),
    );
  }
}
