import '../../app/models/user.dart';
import '../../illuminate/contracts/contracts.dart';
import '../../illuminate/foundation/foundation.dart';
import '../../illuminate/http/http.dart';
import '../../illuminate/validation/validation.dart';
import '../fortify/totp_authenticator.dart';
import 'routes_helpers.dart';
import 'ui_kit_runtime.dart';

/// Registers headless Sanctum/Bearer API routes for Breeze API and Flutter UI Kits.
void registerApiRoutes(Application app, UiKitRuntime runtime) {
  app.router.middleware(['api']).group(() {
    _registerApiAuthRoutes(app, runtime);
    _registerApiSettingsRoutes(app, runtime);
    _registerApiTwoFactorRoutes(app, runtime);
    _registerApiTokensAndTeamsRoutes(app, runtime);
  });
}

void _registerApiAuthRoutes(Application app, UiKitRuntime runtime) {
  app.router.post('/api/register', (Request req) async {
    final user = await registerUserRecord(app, runtime, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    final token = await runtime.tokens.createToken(
      userId: uid,
      name: req.string('device_name', 'flutter-app'),
    );
    return JsonResponse({...token, 'user': safeUserMap(user)}, 201);
  });

  app.router.post('/api/login', (Request req) async {
    final v = app.validation.make(req.all(), {
      'email': 'required|email',
      'password': 'required|string',
    });
    if (!await v.passes()) throw ValidationException(v);

    final row = await app.db
        .connection()
        .table('users')
        .where('email', req.string('email'))
        .firstAsync();
    if (row == null ||
        !app.hash.check(req.string('password'), row['password'].toString())) {
      throw HttpException(422, 'The provided credentials are incorrect.');
    }

    final user = hydrateUiKitUser(row);
    final uid = (user.getAuthIdentifier() as num).toInt();
    if (runtime.enableTwoFactor && await runtime.twoFactor.isEnabled(uid)) {
      return JsonResponse({
        'two_factor': true,
        'challenge_token': signTwoFactorChallengeToken(app, uid),
      });
    }

    final token = await runtime.tokens.createToken(
      userId: uid,
      name: req.string('device_name', 'flutter-app'),
    );
    return JsonResponse({...token, 'user': safeUserMap(user)});
  });

  app.router.post('/api/two-factor-challenge', (Request req) async {
    final uid = verifyTwoFactorChallengeToken(app, req.string('challenge_token'));
    if (uid == null) {
      throw HttpException(422, 'Invalid or expired two-factor challenge token.');
    }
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
    final user = hydrateUiKitUser(row);
    final token = await runtime.tokens.createToken(
      userId: uid,
      name: req.string('device_name', 'flutter-app'),
    );
    return JsonResponse({...token, 'user': safeUserMap(user)});
  });

  app.router.post('/api/logout', (Request req) async {
    final bearer = req.bearerToken();
    if (bearer != null) {
      final tok = await runtime.tokens.findValidToken(bearer);
      if (tok != null) {
        final uid = (tok['tokenable_id'] as num).toInt();
        final tid = (tok['id'] as num).toInt();
        await runtime.tokens.revokeToken(uid, tid);
      }
    }
    return JsonResponse({'logged_out': true});
  });

  app.router.post('/api/forgot-password', (Request req) async {
    final v = app.validation.make(req.all(), {'email': 'required|email'});
    if (!await v.passes()) throw ValidationException(v);
    await createPasswordResetToken(app, req.string('email'));
    return JsonResponse({'status': 'If your email exists, a reset link has been sent.'});
  });

  app.router.post('/api/reset-password', (Request req) async {
    await consumePasswordResetToken(app, req);
    return JsonResponse({'status': 'Password reset successfully.'});
  });
}

void _registerApiSettingsRoutes(Application app, UiKitRuntime runtime) {
  app.router.get('/api/user', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    final pref = await app.db
        .connection()
        .table('user_preferences')
        .where('user_id', uid)
        .firstAsync();
    return JsonResponse({
      ...safeUserMap(user),
      'appearance': pref?['appearance'] ?? 'system',
      'current_team_id': pref?['current_team_id'],
    });
  });

  app.router.patch('/api/settings/profile', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final updated = await updateUserProfile(app, user, req);
    return JsonResponse({'updated': true, 'user': safeUserMap(updated)});
  });

  app.router.delete('/api/settings/profile', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    await deleteUserProfile(app, user, req);
    return JsonResponse({'deleted': true});
  });

  app.router.put('/api/settings/password', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    await updateUserPassword(app, user, req);
    return JsonResponse({'updated': true});
  });

  app.router.get('/api/settings/appearance', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    final pref = await app.db
        .connection()
        .table('user_preferences')
        .where('user_id', uid)
        .firstAsync();
    return JsonResponse({'appearance': pref?['appearance'] ?? 'system'});
  });

  app.router.put('/api/settings/appearance', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final appearance = await updateUserAppearance(app, user, req);
    return JsonResponse({'appearance': appearance});
  });
}

void _registerApiTwoFactorRoutes(Application app, UiKitRuntime runtime) {
  if (!runtime.enableTwoFactor) return;

  app.router.get('/api/settings/two-factor', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    final enabled = await runtime.twoFactor.isEnabled(uid, requireConfirmed: false);
    final confirmed = await runtime.twoFactor.isEnabled(uid, requireConfirmed: true);
    return JsonResponse({
      'two_factor_enabled': confirmed,
      'requires_confirmation': enabled && !confirmed,
    });
  });

  app.router.post('/api/user/two-factor-authentication', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    final setup = await runtime.twoFactor.enable(uid);
    final email = (user is User ? user.email : null) ?? 'user@example.com';
    return JsonResponse({
      'two_factor_enabled': false,
      'otpauth_url': TotpAuthenticator.otpAuthUrl(
        issuer: runtime.twoFactor.issuer,
        accountName: email,
        secret: setup['secret'] as String,
      ),
      'secret': setup['secret'],
      'recovery_codes': setup['recovery_codes'],
    });
  });

  app.router.post('/api/user/confirmed-two-factor-authentication', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    final ok = await runtime.twoFactor.confirm(uid, req.string('code'));
    if (!ok) {
      throw HttpException(422, 'The provided two factor authentication code was invalid.');
    }
    return JsonResponse({'confirmed': true});
  });

  app.router.delete('/api/user/two-factor-authentication', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    await runtime.twoFactor.disable(uid);
    return JsonResponse({'disabled': true});
  });

  app.router.get('/api/user/two-factor-recovery-codes', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    final codes = await runtime.twoFactor.getRecoveryCodes(uid);
    return JsonResponse({'recovery_codes': codes});
  });

  app.router.post('/api/user/two-factor-recovery-codes', (Request req) async {
    final user = await requireApiUser(app, runtime, req);
    final uid = (user.getAuthIdentifier() as num).toInt();
    final codes = await runtime.twoFactor.regenerateRecoveryCodes(uid);
    return JsonResponse({'recovery_codes': codes});
  });
}

void _registerApiTokensAndTeamsRoutes(Application app, UiKitRuntime runtime) {
  if (runtime.enableApiTokens) {
    app.router.get('/api/user/api-tokens', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final list = await runtime.tokens.listForUser(uid);
      return JsonResponse({'tokens': list});
    });

    app.router.post('/api/user/api-tokens', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final v = app.validation.make(req.all(), {'name': 'required|string|max:255'});
      if (!await v.passes()) throw ValidationException(v);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final rawAbilities = req.input('permissions') ?? req.input('abilities');
      final abilities = rawAbilities is List
          ? rawAbilities.map((e) => e.toString()).toList()
          : const ['create', 'read', 'update', 'delete'];
      final created = await runtime.tokens.createToken(
        userId: uid,
        name: req.string('name'),
        abilities: abilities,
      );
      return JsonResponse(created, 201);
    });

    app.router.delete('/api/user/api-tokens/{id}', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final tid = int.tryParse(req.routeParam('id') ?? '');
      if (tid == null) throw HttpException(400, 'Invalid token id.');
      await runtime.tokens.revokeToken(uid, tid);
      return JsonResponse({'deleted': true});
    });
  }

  if (runtime.enableTeams) {
    app.router.get('/api/teams', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final allTeams = await runtime.teams.allTeamsForUser(uid);
      return JsonResponse({'teams': allTeams});
    });

    app.router.post('/api/teams', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final v = app.validation.make(req.all(), {'name': 'required|string|max:255'});
      if (!await v.passes()) throw ValidationException(v);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final team = await runtime.teams.createTeam(
        ownerId: uid,
        name: req.string('name'),
      );
      return JsonResponse({'team': team}, 201);
    });

    app.router.put('/api/teams/{id}', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
      await runtime.teams.updateTeamName(
        tid,
        (user.getAuthIdentifier() as num).toInt(),
        req.string('name'),
      );
      return JsonResponse({'updated': true});
    });

    app.router.delete('/api/teams/{id}', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
      await runtime.teams.deleteTeam(tid, (user.getAuthIdentifier() as num).toInt());
      return JsonResponse({'deleted': true});
    });

    app.router.put('/api/current-team', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final tid = req.integer('team_id', -1);
      await runtime.teams.setCurrentTeam((user.getAuthIdentifier() as num).toInt(), tid);
      return JsonResponse({'current_team_id': tid});
    });

    app.router.post('/api/teams/{id}/members', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
      await runtime.teams.addMember(
        teamId: tid,
        actingUserId: (user.getAuthIdentifier() as num).toInt(),
        memberUserId: req.integer('user_id', -1),
        role: req.string('role', 'editor'),
      );
      return JsonResponse({'added': true}, 201);
    });

    app.router.delete('/api/teams/{id}/members/{userId}', (Request req) async {
      final user = await requireApiUser(app, runtime, req);
      final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
      final mid = int.tryParse(req.routeParam('userId') ?? '') ?? -1;
      await runtime.teams.removeMember(
        teamId: tid,
        actingUserId: (user.getAuthIdentifier() as num).toInt(),
        memberUserId: mid,
      );
      return JsonResponse({'removed': true});
    });
  }
}
