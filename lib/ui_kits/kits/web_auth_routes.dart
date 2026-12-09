import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../illuminate/auth/auth.dart';
import '../../illuminate/contracts/contracts.dart';
import '../../illuminate/foundation/foundation.dart';
import '../../illuminate/http/http.dart';
import '../../illuminate/support/support.dart';
import '../../illuminate/validation/validation.dart';
import '../fortify/totp_authenticator.dart';
import 'routes_helpers.dart';
import 'ui_kit_kind.dart';
import 'ui_kit_runtime.dart';

/// Registers guest authentication, password reset, 2FA challenge, email verification,
/// and authenticated dashboard web routes.
void registerWebAuthRoutes(Application app, UiKitRuntime runtime, UiKitKind kit) {
  app.router.get('/login', (Request req) async {
    final u = await resolveWebUser(app, req);
    if (u != null) return RedirectResponse(kit.dashboardPath);
    if (runtime.workOs?.isConfigured == true && !req.boolean('local')) {
      final state = Str.random(32);
      sessionStore(req)?.put('workos_state', state);
      return RedirectResponse(runtime.workOs!.authorizationUrl(
        redirectUri: app.url.to('/authenticate'),
        state: state,
      ));
    }
    return renderUiKitPage(
      app,
      req,
      kit,
      viewName: 'auth.login',
      inertiaComponent: 'auth/Login',
      title: 'Log in',
      props: {'canResetPassword': true, 'canRegister': true},
    );
  }).name('login');

  app.router.post('/login', (Request req) async {
    final v = app.validation.make(req.all(), {
      'email': 'required|email',
      'password': 'required|string',
    });
    if (!await v.passes()) throw ValidationException(v);

    final conn = app.db.connection();
    final row = await conn
        .table('users')
        .where('email', req.string('email'))
        .firstAsync();
    final guard = buildSessionGuard(app, req);
    final provider = DatabaseUserProvider(conn, app.hash, modelFactory: hydrateUiKitUser);

    if (row == null) {
      // Constant-work verification via SessionGuard.attempt on dummy password
      await guard.attempt({'email': req.string('email'), 'password': req.string('password')});
      throw HttpException(422, 'These credentials do not match our records.');
    }

    final user = hydrateUiKitUser(row);
    if (!provider.validateCredentials(user, {'password': req.string('password')})) {
      throw HttpException(422, 'These credentials do not match our records.');
    }

    final uid = (user.getAuthIdentifier() as num).toInt();
    if (runtime.enableTwoFactor && await runtime.twoFactor.isEnabled(uid)) {
      final sess = sessionStore(req);
      sess?.put('login.id', uid);
      await sess?.regenerate();
      return req.expectsJson()
          ? JsonResponse({'two_factor': true})
          : RedirectResponse('/two-factor-challenge');
    }

    await guard.login(user);
    return req.expectsJson()
        ? JsonResponse({'redirect': kit.dashboardPath, 'user': user.toArray()})
        : RedirectResponse(kit.dashboardPath);
  });

  app.router.get('/register', (Request req) async {
    if (await resolveWebUser(app, req) != null) {
      return RedirectResponse(kit.dashboardPath);
    }
    return renderUiKitPage(
      app,
      req,
      kit,
      viewName: 'auth.register',
      inertiaComponent: 'auth/Register',
      title: 'Register',
    );
  }).name('register');

  app.router.post('/register', (Request req) async {
    final user = await registerUserRecord(app, runtime, req);
    await buildSessionGuard(app, req).login(user);
    return req.expectsJson()
        ? JsonResponse({'redirect': kit.dashboardPath, 'user': user.toArray()}, 201)
        : RedirectResponse(kit.dashboardPath);
  });

  app.router.post('/logout', (Request req) async {
    await buildSessionGuard(app, req).logout();
    return req.expectsJson() ? JsonResponse({'logged_out': true}) : RedirectResponse('/');
  }).name('logout');

  app.router.get('/forgot-password', (Request req) {
    return renderUiKitPage(
      app,
      req,
      kit,
      viewName: 'auth.forgot-password',
      inertiaComponent: 'auth/ForgotPassword',
      title: 'Forgot password',
    );
  });

  app.router.post('/forgot-password', (Request req) async {
    final v = app.validation.make(req.all(), {'email': 'required|email'});
    if (!await v.passes()) throw ValidationException(v);
    await createPasswordResetToken(app, req.string('email'));
    return req.expectsJson()
        ? JsonResponse({'status': 'If your email exists, a reset link has been sent.'})
        : RedirectResponse('/forgot-password');
  });

  app.router.post('/reset-password', (Request req) async {
    await consumePasswordResetToken(app, req);
    return req.expectsJson()
        ? JsonResponse({'status': 'Password reset successfully.'})
        : RedirectResponse('/login');
  });

  app.router.get('/two-factor-challenge', (Request req) {
    return renderUiKitPage(
      app,
      req,
      kit,
      viewName: 'auth.two-factor-challenge',
      inertiaComponent: 'auth/TwoFactorChallenge',
      title: 'Two-factor authentication',
    );
  });

  app.router.post('/two-factor-challenge', (Request req) async {
    final sess = sessionStore(req);
    final pendingId = sess?.get('login.id');
    if (pendingId == null) {
      throw HttpException(422, 'No pending two-factor authentication challenge.');
    }
    final uid = (pendingId as num).toInt();
    final ok = await runtime.twoFactor.verifyChallenge(
      uid,
      code: req.input('code')?.toString(),
      recoveryCode: req.input('recovery_code')?.toString(),
    );
    if (!ok) {
      throw HttpException(422, 'The provided two factor authentication code was invalid.');
    }

    final row = await app.db.connection().table('users').where('id', uid).firstAsync();
    if (row == null) throw HttpException(404, 'User not found.');
    sess?.forget('login.id');
    await buildSessionGuard(app, req).login(hydrateUiKitUser(row));

    return req.expectsJson()
        ? JsonResponse({'redirect': kit.dashboardPath})
        : RedirectResponse(kit.dashboardPath);
  });

  app.router.get('/verify-email', (Request req) async {
    final user = await requireWebUser(app, req);
    return renderUiKitPage(
      app,
      req,
      kit,
      viewName: 'auth.verify-email',
      inertiaComponent: 'auth/VerifyEmail',
      title: 'Email verification',
      props: {'user': safeUserMap(user)},
    );
  });

  app.router.get('/verify-email/{id}/{hash}', (Request req) async {
    final uid = int.tryParse(req.routeParam('id') ?? '');
    final providedHash = req.routeParam('hash') ?? '';
    final sig = req.string('signature');
    if (uid == null) throw HttpException(403, 'Invalid verification link.');

    final row = await app.db.connection().table('users').where('id', uid).firstAsync();
    if (row == null) throw HttpException(404, 'User not found.');

    final emailHash = sha1.convert(utf8.encode(row['email'].toString())).toString();
    final expectedSig = signEmailVerification(app, uid, emailHash);
    if (!constantTimeEquals(providedHash, emailHash) ||
        !constantTimeEquals(sig, expectedSig)) {
      throw HttpException(403, 'Invalid verification signature.');
    }

    await app.db.connection().table('users').where('id', uid).updateAsync({
      'email_verified_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
    return req.expectsJson()
        ? JsonResponse({'verified': true})
        : RedirectResponse(kit.dashboardPath);
  });

  app.router.get(kit.dashboardPath, (Request req) async {
    final user = await requireWebUser(app, req);
    return renderUiKitPage(
      app,
      req,
      kit,
      viewName: kit.usesHomeRoute ? 'home' : 'dashboard',
      inertiaComponent: 'Dashboard',
      title: kit.usesHomeRoute ? 'Home' : 'Dashboard',
      props: {'user': safeUserMap(user)},
    );
  }).name(kit.usesHomeRoute ? 'home' : 'dashboard');
}
