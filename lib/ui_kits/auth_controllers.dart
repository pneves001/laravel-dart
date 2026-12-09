/// Complete UI Kit Auth, Email Verification, Password Reset, Profile/Password/Appearance
/// Settings, Two-Factor Challenge, API Tokens, and Teams Controllers for Laravel Dart.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../illuminate/foundation/foundation.dart';
import 'inertia.dart';
import 'kits/api_routes.dart';
import 'kits/routes_helpers.dart';
import 'kits/ui_kit_kind.dart';
import 'kits/ui_kit_runtime.dart';
import 'kits/web_auth_routes.dart';
import 'kits/web_settings_routes.dart';
import 'kits/web_teams_tokens_routes.dart';
import 'kits/workos_auth_kit.dart';
import 'livewire.dart';

export 'kits/routes_helpers.dart' show PassportSigningFallback;
export 'kits/ui_kit_kind.dart';
export 'kits/ui_kit_runtime.dart';
export 'kits/workos_auth_kit.dart';

/// Registers complete HTTP routes and middleware for any selected Laravel UI Kit.
class UiKitRoutes {
  UiKitRoutes._();

  static UiKitRuntime register(
    Application app, {
    UiKitKind kit = UiKitKind.starterReact,
    bool? enableTeams,
    bool? enableTwoFactor,
    bool? enableApiTokens,
    WorkOsAuthKit? workOs,
  }) {
    final runtime = UiKitRuntime(
      app,
      kit: kit,
      enableTeams: enableTeams,
      enableTwoFactor: enableTwoFactor,
      enableApiTokens: enableApiTokens,
      workOs: workOs,
    );

    if (kit.isLivewire) {
      LivewireManager.routes(app.router, runtime.livewire);
    }

    if (kit.isApiOnly || kit.isFlutter) {
      registerApiRoutes(app, runtime);
      return runtime;
    }

    final webMiddleware = <dynamic>[
      'web',
      if (kit.isInertia)
        HandleInertiaRequests(
          appName: app.config.get<String>('app.name') ?? 'Laravel',
          sharedResolver: (req) => {
            'kit': kit.id,
            'features': {
              'teams': runtime.enableTeams,
              'twoFactor': runtime.enableTwoFactor,
              'apiTokens': runtime.enableApiTokens,
              'workos': runtime.workOs?.isConfigured ?? false,
            },
          },
        ),
    ];

    app.router.middleware(webMiddleware).group(() {
      registerWebAuthRoutes(app, runtime, kit);
      registerWebSettingsRoutes(app, runtime, kit);
      registerWebTeamsTokensRoutes(app, runtime, kit);
    });

    return runtime;
  }

  static String signEmailVerificationUrl(
    Application app, {
    required int userId,
    required String email,
  }) {
    final emailHash = sha1.convert(utf8.encode(email)).toString();
    final sig = signEmailVerification(app, userId, emailHash);
    return '/verify-email/$userId/$emailHash?signature=$sig';
  }
}
