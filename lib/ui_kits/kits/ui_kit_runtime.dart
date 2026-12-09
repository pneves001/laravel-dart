import '../../illuminate/foundation/foundation.dart';
import '../fortify/browser_session_service.dart';
import '../fortify/personal_token_service.dart';
import '../fortify/team_service.dart';
import '../fortify/two_factor_service.dart';
import '../livewire/manager.dart';
import 'ui_kit_kind.dart';
import 'workos_auth_kit.dart';

/// Session-aware authentication & settings runtime bundled for UI Kit routes.
class UiKitRuntime {
  final Application app;
  final UiKitKind kit;
  final bool enableTeams;
  final bool enableTwoFactor;
  final bool enableApiTokens;
  final WorkOsAuthKit? workOs;
  late final TwoFactorService twoFactor;
  late final PersonalTokenService tokens;
  late final TeamService teams;
  late final BrowserSessionService browserSessions;
  late final LivewireManager livewire;

  UiKitRuntime(
    this.app, {
    this.kit = UiKitKind.starterReact,
    bool? enableTeams,
    bool? enableTwoFactor,
    bool? enableApiTokens,
    this.workOs,
  })  : enableTeams = enableTeams ?? (kit.isJetstream || kit.isFlutter),
        enableTwoFactor =
            enableTwoFactor ?? (kit.isStarterKit || kit.isJetstream || kit.isFlutter),
        enableApiTokens =
            enableApiTokens ?? (kit.isJetstream || kit.isApiOnly || kit.isFlutter) {
    final conn = app.db.connection();
    final appKey = app.config.get<String>('app.key') ?? '';
    twoFactor = TwoFactorService(
      conn,
      encrypter: app.encrypter,
      issuer: app.config.get<String>('app.name') ?? 'Laravel',
    );
    tokens = PersonalTokenService(conn);
    teams = TeamService(conn);
    browserSessions = BrowserSessionService(conn);
    livewire = LivewireManager(
      signingSecret: appKey.isNotEmpty ? appKey : null,
      presenceVerifier: app.validation.presenceVerifier,
    );
  }
}
