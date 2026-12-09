/// Optional WorkOS AuthKit SSO configuration (Laravel Starter Kit WorkOS option).
class WorkOsAuthKit {
  final String clientId;
  final String apiKey;

  const WorkOsAuthKit({
    required this.clientId,
    required this.apiKey,
  });

  bool get isConfigured => clientId.isNotEmpty && apiKey.isNotEmpty;

  String authorizationUrl({
    required String redirectUri,
    required String state,
    String provider = 'authkit',
  }) {
    return Uri.https('api.workos.com', '/user_management/authorize', {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'provider': provider,
      'state': state,
    }).toString();
  }
}
