import '../../app/models/user.dart';
import '../../illuminate/contracts/contracts.dart';
import '../../illuminate/foundation/foundation.dart';
import '../../illuminate/http/http.dart';
import '../fortify/totp_authenticator.dart';
import 'routes_helpers.dart';
import 'ui_kit_kind.dart';
import 'ui_kit_runtime.dart';

/// Registers profile, password, appearance, two-factor management, and browser-session web routes.
void registerWebSettingsRoutes(Application app, UiKitRuntime runtime, UiKitKind kit) {
  app.router.get('/settings/profile', (Request req) async {
    final user = await requireWebUser(app, req);
    return renderUiKitPage(
      app,
      req,
      kit,
      viewName: 'settings.profile',
      inertiaComponent: 'settings/Profile',
      title: 'Profile settings',
      props: {'user': safeUserMap(user), 'mustVerifyEmail': true},
    );
  });

  app.router.patch('/settings/profile', (Request req) async {
    final user = await requireWebUser(app, req);
    await updateUserProfile(app, user, req);
    return req.expectsJson()
        ? JsonResponse({'updated': true})
        : RedirectResponse('/settings/profile');
  });

  app.router.delete('/settings/profile', (Request req) async {
    final user = await requireWebUser(app, req);
    await deleteUserProfile(app, user, req);
    await buildSessionGuard(app, req).logout();
    return req.expectsJson() ? JsonResponse({'deleted': true}) : RedirectResponse('/');
  });

  app.router.get('/settings/password', (Request req) async {
    await requireWebUser(app, req);
    return renderUiKitPage(
      app,
      req,
      kit,
      viewName: 'settings.password',
      inertiaComponent: 'settings/Password',
      title: 'Password settings',
    );
  });

  app.router.put('/settings/password', (Request req) async {
    final user = await requireWebUser(app, req);
    await updateUserPassword(app, user, req);
    return req.expectsJson()
        ? JsonResponse({'updated': true})
        : RedirectResponse('/settings/password');
  });

  app.router.get('/settings/appearance', (Request req) async {
    final user = await requireWebUser(app, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    final pref = await app.db
        .connection()
        .table('user_preferences')
        .where('user_id', uid)
        .firstAsync();
    return renderUiKitPage(
      app,
      req,
      kit,
      viewName: 'settings.appearance',
      inertiaComponent: 'settings/Appearance',
      title: 'Appearance settings',
      props: {'appearance': pref?['appearance'] ?? 'system'},
    );
  });

  app.router.put('/settings/appearance', (Request req) async {
    final user = await requireWebUser(app, req);
    final appearance = await updateUserAppearance(app, user, req);
    return JsonResponse({'appearance': appearance});
  });

  if (runtime.enableTwoFactor) {
    app.router.get('/settings/two-factor', (Request req) async {
      final user = await requireWebUser(app, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final enabled = await runtime.twoFactor.isEnabled(uid, requireConfirmed: false);
      final confirmed = await runtime.twoFactor.isEnabled(uid, requireConfirmed: true);
      return renderUiKitPage(
        app,
        req,
        kit,
        viewName: 'settings.two-factor',
        inertiaComponent: 'settings/TwoFactor',
        title: 'Two-Factor Authentication',
        props: {
          'twoFactorEnabled': confirmed,
          'requiresConfirmation': enabled && !confirmed,
        },
      );
    });

    app.router.post('/user/two-factor-authentication', (Request req) async {
      final user = await requireWebUser(app, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final setup = await runtime.twoFactor.enable(uid);
      final email = (user is User ? user.email : null) ?? 'user@example.com';
      return JsonResponse({
        'two_factor_enabled': false,
        'qr_svg': TotpAuthenticator.qrCodeSvg(
          issuer: runtime.twoFactor.issuer,
          accountName: email,
          secret: setup['secret'] as String,
        ),
        'secret': setup['secret'],
        'recovery_codes': setup['recovery_codes'],
      });
    });

    app.router.post('/user/confirmed-two-factor-authentication', (Request req) async {
      final user = await requireWebUser(app, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final ok = await runtime.twoFactor.confirm(uid, req.string('code'));
      if (!ok) {
        throw HttpException(422, 'The provided two factor authentication code was invalid.');
      }
      return JsonResponse({'confirmed': true});
    });

    app.router.delete('/user/two-factor-authentication', (Request req) async {
      final user = await requireWebUser(app, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      await runtime.twoFactor.disable(uid);
      return JsonResponse({'disabled': true});
    });

    app.router.get('/user/two-factor-recovery-codes', (Request req) async {
      final user = await requireWebUser(app, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final codes = await runtime.twoFactor.getRecoveryCodes(uid);
      return JsonResponse({'recovery_codes': codes});
    });

    app.router.post('/user/two-factor-recovery-codes', (Request req) async {
      final user = await requireWebUser(app, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final codes = await runtime.twoFactor.regenerateRecoveryCodes(uid);
      return JsonResponse({'recovery_codes': codes});
    });
  }

  app.router.post('/user/other-browser-sessions', (Request req) async {
    final user = await requireWebUser(app, req);
    final pw = req.string('password');
    if (pw.isEmpty || !app.hash.check(pw, user.getAuthPassword() ?? '')) {
      throw HttpException(422, 'This password does not match our records.');
    }
    final uid = (user.getAuthIdentifier() as num).toInt();
    final currentId = sessionStore(req)?.getId() ?? '';
    final removed = await runtime.browserSessions.logoutOtherBrowserSessions(uid, currentId);
    return JsonResponse({'removed_sessions': removed});
  });
}
