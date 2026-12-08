/// Complete UI Kit Auth, Email Verification, Password Reset, Profile/Password/Appearance
/// Settings, Two-Factor Challenge, API Tokens, and Teams Controllers for Laravel Dart.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../app/models/user.dart';
import '../illuminate/auth/auth.dart';
import '../illuminate/contracts/contracts.dart';
import '../illuminate/foundation/foundation.dart';
import '../illuminate/http/http.dart';
import '../illuminate/session/session.dart';
import '../illuminate/support/support.dart';
import '../illuminate/validation/validation.dart';
import 'fortify_two_factor.dart';
import 'inertia.dart';
import 'livewire.dart';

/// All official Laravel UI Kits & Starter Kits supported by Laravel Dart.
enum UiKitKind {
  laravelUiBootstrap('ui:bootstrap', 'laravel/ui', 'Bootstrap 5 + Blade Auth'),
  laravelUiVue('ui:vue', 'laravel/ui', 'Vue 3 + Bootstrap Auth'),
  laravelUiReact('ui:react', 'laravel/ui', 'React + Bootstrap Auth'),
  breezeBlade('breeze:blade', 'laravel/breeze', 'Blade + Alpine.js + Tailwind'),
  breezeLivewire('breeze:livewire', 'laravel/breeze', 'Livewire Volt + Tailwind'),
  breezeReact('breeze:react', 'laravel/breeze', 'Inertia + React + Tailwind'),
  breezeVue('breeze:vue', 'laravel/breeze', 'Inertia + Vue + Tailwind'),
  breezeApi('breeze:api', 'laravel/breeze', 'Headless API Auth (Sanctum/Bearer)'),
  jetstreamLivewire('jetstream:livewire', 'laravel/jetstream', 'Livewire + Jetstream Teams/2FA/API'),
  jetstreamInertia('jetstream:inertia', 'laravel/jetstream', 'Inertia + Vue + Jetstream Teams/2FA/API'),
  starterLivewire('starter:livewire', 'laravel/livewire-starter-kit', 'Livewire + Flux UI + Tailwind v4'),
  starterReact('starter:react', 'laravel/react-starter-kit', 'Inertia v2 + React 19 + shadcn/ui + Tailwind v4'),
  starterVue('starter:vue', 'laravel/vue-starter-kit', 'Inertia v2 + Vue 3 + Reka UI + Tailwind v4'),
  starterSvelte('starter:svelte', 'laravel/svelte-starter-kit', 'Inertia v2 + Svelte 5 + Tailwind v4'),
  flutter('flutter', 'laravel/flutter-starter-kit', 'Flutter + Material 3 + Reverb + Bearer Auth');

  final String id;
  final String package;
  final String label;

  const UiKitKind(this.id, this.package, this.label);

  bool get isInertia =>
      this == breezeReact ||
      this == breezeVue ||
      this == jetstreamInertia ||
      this == starterReact ||
      this == starterVue ||
      this == starterSvelte;

  bool get isLivewire =>
      this == breezeLivewire ||
      this == jetstreamLivewire ||
      this == starterLivewire;

  bool get isApiOnly => this == breezeApi;

  bool get isFlutter => this == flutter;

  bool get isJetstream =>
      this == jetstreamLivewire || this == jetstreamInertia;

  bool get isStarterKit =>
      this == starterLivewire ||
      this == starterReact ||
      this == starterVue ||
      this == starterSvelte;

  bool get usesHomeRoute =>
      this == laravelUiBootstrap ||
      this == laravelUiVue ||
      this == laravelUiReact;

  String get dashboardPath => usesHomeRoute ? '/home' : '/dashboard';

  /// Parse kit identifiers like `starter:react`, `breeze:blade`, `jetstream:livewire`, `ui:bootstrap`, etc.
  static UiKitKind parse(String input) {
    final normalized = input.trim().toLowerCase().replaceAll('_', ':');
    for (final k in values) {
      if (k.id == normalized || k.name.toLowerCase() == normalized) return k;
    }
    switch (normalized) {
      case 'livewire':
      case 'flux':
        return starterLivewire;
      case 'react':
        return starterReact;
      case 'vue':
        return starterVue;
      case 'svelte':
        return starterSvelte;
      case 'blade':
      case 'breeze':
        return breezeBlade;
      case 'api':
        return breezeApi;
      case 'flutter':
      case 'starter:flutter':
        return flutter;
      case 'jetstream':
        return jetstreamLivewire;
      case 'bootstrap':
      case 'ui':
        return laravelUiBootstrap;
      default:
        throw ArgumentError(
          'Unknown UI kit [$input]. Supported: ${values.map((e) => e.id).join(', ')}',
        );
    }
  }
}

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

/// Registers complete HTTP routes and middleware for any selected Laravel UI Kit.
class UiKitRoutes {
  UiKitRoutes._();

  static const Set<String> _allowedAppearances = {'light', 'dark', 'system'};
  static const HtmlEscape _html = HtmlEscape(HtmlEscapeMode.element);
  static const HtmlEscape _attr = HtmlEscape(HtmlEscapeMode.attribute);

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
      _registerApiRoutes(app, runtime);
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
      // Guest Authentication Routes
      app.router.get('/login', (Request req) async {
        final u = await _resolveUser(app, runtime, req);
        if (u != null) return RedirectResponse(kit.dashboardPath);
        if (runtime.workOs?.isConfigured == true && !req.boolean('local')) {
          final state = Str.random(32);
          _session(req)?.put('workos_state', state);
          return RedirectResponse(runtime.workOs!.authorizationUrl(
            redirectUri: app.url.to('/authenticate'),
            state: state,
          ));
        }
        return _renderPage(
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
        if (!await v.passes()) {
          throw ValidationException(v);
        }

        final conn = app.db.connection();
        final row = await conn
            .table('users')
            .where('email', req.string('email'))
            .firstAsync();
        final guard = _sessionGuard(app, req);
        final provider = DatabaseUserProvider(conn, app.hash, modelFactory: _hydrateUser);

        if (row == null) {
          // Constant-work verification via SessionGuard.attempt on dummy password
          await guard.attempt({'email': req.string('email'), 'password': req.string('password')});
          throw HttpException(422, 'These credentials do not match our records.');
        }

        final user = _hydrateUser(row);
        if (!provider.validateCredentials(user, {'password': req.string('password')})) {
          throw HttpException(422, 'These credentials do not match our records.');
        }

        final uid = (user.getAuthIdentifier() as num).toInt();
        if (runtime.enableTwoFactor && await runtime.twoFactor.isEnabled(uid)) {
          final sess = _session(req);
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
        if (await _resolveUser(app, runtime, req) != null) {
          return RedirectResponse(kit.dashboardPath);
        }
        return _renderPage(
          app,
          req,
          kit,
          viewName: 'auth.register',
          inertiaComponent: 'auth/Register',
          title: 'Register',
        );
      }).name('register');

      app.router.post('/register', (Request req) async {
        final v = app.validation.make(req.all(), {
          'name': 'required|string|max:255',
          'email': 'required|email|unique:users,email',
          'password': 'required|string|min:8|confirmed',
        });
        if (!await v.passes()) {
          throw ValidationException(v);
        }

        final now = DateTime.now().toIso8601String();
        final id = await app.db.connection().table('users').insertAsync({
          'name': req.string('name'),
          'email': req.string('email'),
          'password': app.hash.make(req.string('password')),
          'created_at': now,
          'updated_at': now,
        });

        if (runtime.enableTeams) {
          await runtime.teams.ensurePersonalTeam(id, req.string('name'));
        }

        final createdRow =
            await app.db.connection().table('users').where('id', id).firstAsync();
        final user = _hydrateUser(createdRow!);
        await _sessionGuard(app, req).login(user);

        return req.expectsJson()
            ? JsonResponse({'redirect': kit.dashboardPath, 'user': user.toArray()}, 201)
            : RedirectResponse(kit.dashboardPath);
      });

      app.router.post('/logout', (Request req) async {
        await _sessionGuard(app, req).logout();
        return req.expectsJson() ? JsonResponse({'logged_out': true}) : RedirectResponse('/');
      }).name('logout');

      // Password Reset
      app.router.get('/forgot-password', (Request req) {
        return _renderPage(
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
        final email = req.string('email');
        final user = await app.db.connection().table('users').where('email', email).firstAsync();
        if (user != null) {
          final plainToken = Str.random(64);
          final hashed = PersonalTokenService.hashToken(plainToken);
          await app.db.connection().table('password_reset_tokens').where('email', email).deleteAsync();
          await app.db.connection().table('password_reset_tokens').insertAsync({
            'email': email,
            'token': hashed,
            'created_at': DateTime.now().toIso8601String(),
          });
        }
        return req.expectsJson()
            ? JsonResponse({'status': 'If your email exists, a reset link has been sent.'})
            : RedirectResponse('/forgot-password');
      });

      app.router.post('/reset-password', (Request req) async {
        final v = app.validation.make(req.all(), {
          'token': 'required|string',
          'email': 'required|email',
          'password': 'required|string|min:8|confirmed',
        });
        if (!await v.passes()) throw ValidationException(v);

        final email = req.string('email');
        final tokenHash = PersonalTokenService.hashToken(req.string('token'));
        final resetRow = await app.db
            .connection()
            .table('password_reset_tokens')
            .where('email', email)
            .where('token', tokenHash)
            .firstAsync();
        if (resetRow == null) {
          throw HttpException(422, 'Invalid or expired password reset token.');
        }

        await app.db.connection().table('users').where('email', email).updateAsync({
          'password': app.hash.make(req.string('password')),
          'updated_at': DateTime.now().toIso8601String(),
        });
        await app.db.connection().table('password_reset_tokens').where('email', email).deleteAsync();
        return req.expectsJson()
            ? JsonResponse({'status': 'Password reset successfully.'})
            : RedirectResponse('/login');
      });

      // Two-Factor Login Challenge
      app.router.get('/two-factor-challenge', (Request req) {
        return _renderPage(
          app,
          req,
          kit,
          viewName: 'auth.two-factor-challenge',
          inertiaComponent: 'auth/TwoFactorChallenge',
          title: 'Two-factor authentication',
        );
      });

      app.router.post('/two-factor-challenge', (Request req) async {
        final sess = _session(req);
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
        await _sessionGuard(app, req).login(_hydrateUser(row));

        return req.expectsJson()
            ? JsonResponse({'redirect': kit.dashboardPath})
            : RedirectResponse(kit.dashboardPath);
      });

      // Email Verification
      app.router.get('/verify-email', (Request req) async {
        final user = await _requireUser(app, runtime, req);
        return _renderPage(
          app,
          req,
          kit,
          viewName: 'auth.verify-email',
          inertiaComponent: 'auth/VerifyEmail',
          title: 'Email verification',
          props: {'user': _safeUserMap(user)},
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
        final expectedSig = _signEmailVerification(app, uid, emailHash);
        if (!_constantTimeEquals(providedHash, emailHash) ||
            !_constantTimeEquals(sig, expectedSig)) {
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

      // Authenticated Dashboard / Home
      app.router.get(kit.dashboardPath, (Request req) async {
        final user = await _requireUser(app, runtime, req);
        return _renderPage(
          app,
          req,
          kit,
          viewName: kit.usesHomeRoute ? 'home' : 'dashboard',
          inertiaComponent: 'Dashboard',
          title: kit.usesHomeRoute ? 'Home' : 'Dashboard',
          props: {'user': _safeUserMap(user)},
        );
      }).name(kit.usesHomeRoute ? 'home' : 'dashboard');

      // Profile Settings (Starter Kits + Breeze + Jetstream)
      app.router.get('/settings/profile', (Request req) async {
        final user = await _requireUser(app, runtime, req);
        return _renderPage(
          app,
          req,
          kit,
          viewName: 'settings.profile',
          inertiaComponent: 'settings/Profile',
          title: 'Profile settings',
          props: {'user': _safeUserMap(user), 'mustVerifyEmail': true},
        );
      });

      app.router.patch('/settings/profile', (Request req) async {
        final user = await _requireUser(app, runtime, req);
        await _updateUserProfile(app, user, req);
        return req.expectsJson()
            ? JsonResponse({'updated': true})
            : RedirectResponse('/settings/profile');
      });

      app.router.delete('/settings/profile', (Request req) async {
        final user = await _requireUser(app, runtime, req);
        await _deleteUserProfile(app, user, req);
        await _sessionGuard(app, req).logout();
        return req.expectsJson() ? JsonResponse({'deleted': true}) : RedirectResponse('/');
      });

      // Password Settings
      app.router.get('/settings/password', (Request req) async {
        await _requireUser(app, runtime, req);
        return _renderPage(
          app,
          req,
          kit,
          viewName: 'settings.password',
          inertiaComponent: 'settings/Password',
          title: 'Password settings',
        );
      });

      app.router.put('/settings/password', (Request req) async {
        final user = await _requireUser(app, runtime, req);
        await _updateUserPassword(app, user, req);
        return req.expectsJson()
            ? JsonResponse({'updated': true})
            : RedirectResponse('/settings/password');
      });

      // Appearance Settings (Laravel 12/13 Starter Kit)
      app.router.get('/settings/appearance', (Request req) async {
        final user = await _requireUser(app, runtime, req);
        final uid = (user.getAuthIdentifier() as num).toInt();
        final pref = await app.db
            .connection()
            .table('user_preferences')
            .where('user_id', uid)
            .firstAsync();
        return _renderPage(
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
        final user = await _requireUser(app, runtime, req);
        final appearance = await _updateUserAppearance(app, user, req);
        return JsonResponse({'appearance': appearance});
      });

      // Two-Factor Management Routes
      if (runtime.enableTwoFactor) {
        app.router.get('/settings/two-factor', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final enabled = await runtime.twoFactor.isEnabled(uid, requireConfirmed: false);
          final confirmed = await runtime.twoFactor.isEnabled(uid, requireConfirmed: true);
          return _renderPage(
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
          final user = await _requireUser(app, runtime, req);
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
          final user = await _requireUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final ok = await runtime.twoFactor.confirm(uid, req.string('code'));
          if (!ok) {
            throw HttpException(422, 'The provided two factor authentication code was invalid.');
          }
          return JsonResponse({'confirmed': true});
        });

        app.router.delete('/user/two-factor-authentication', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          await runtime.twoFactor.disable(uid);
          return JsonResponse({'disabled': true});
        });

        app.router.get('/user/two-factor-recovery-codes', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final codes = await runtime.twoFactor.getRecoveryCodes(uid);
          return JsonResponse({'recovery_codes': codes});
        });

        app.router.post('/user/two-factor-recovery-codes', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final codes = await runtime.twoFactor.regenerateRecoveryCodes(uid);
          return JsonResponse({'recovery_codes': codes});
        });
      }

      // Jetstream Browser Session Logout
      app.router.post('/user/other-browser-sessions', (Request req) async {
        final user = await _requireUser(app, runtime, req);
        final pw = req.string('password');
        if (pw.isEmpty || !app.hash.check(pw, user.getAuthPassword() ?? '')) {
          throw HttpException(422, 'This password does not match our records.');
        }
        final uid = (user.getAuthIdentifier() as num).toInt();
        final currentId = _session(req)?.getId() ?? '';
        final removed = await runtime.browserSessions.logoutOtherBrowserSessions(uid, currentId);
        return JsonResponse({'removed_sessions': removed});
      });

      // Jetstream API Tokens
      if (runtime.enableApiTokens) {
        app.router.get('/user/api-tokens', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final list = await runtime.tokens.listForUser(uid);
          return kit.isInertia && req.header('x-inertia') == 'true'
              ? Inertia.render(req, 'API/Index', {'tokens': list})
              : JsonResponse({'tokens': list});
        });

        app.router.post('/user/api-tokens', (Request req) async {
          final user = await _requireUser(app, runtime, req);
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

        app.router.delete('/user/api-tokens/{id}', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final tid = int.tryParse(req.routeParam('id') ?? '');
          if (tid == null) throw HttpException(400, 'Invalid token id.');
          await runtime.tokens.revokeToken(uid, tid);
          return JsonResponse({'deleted': true});
        });
      }

      // Jetstream Teams Management
      if (runtime.enableTeams) {
        app.router.get('/teams', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final allTeams = await runtime.teams.allTeamsForUser(uid);
          return JsonResponse({'teams': allTeams});
        });

        app.router.post('/teams', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final v = app.validation.make(req.all(), {'name': 'required|string|max:255'});
          if (!await v.passes()) throw ValidationException(v);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final team = await runtime.teams.createTeam(
            ownerId: uid,
            name: req.string('name'),
          );
          return JsonResponse({'team': team}, 201);
        });

        app.router.put('/teams/{id}', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
          await runtime.teams.updateTeamName(
            tid,
            (user.getAuthIdentifier() as num).toInt(),
            req.string('name'),
          );
          return JsonResponse({'updated': true});
        });

        app.router.delete('/teams/{id}', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
          await runtime.teams.deleteTeam(tid, (user.getAuthIdentifier() as num).toInt());
          return JsonResponse({'deleted': true});
        });

        app.router.put('/current-team', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final tid = req.integer('team_id', -1);
          await runtime.teams.setCurrentTeam((user.getAuthIdentifier() as num).toInt(), tid);
          return JsonResponse({'current_team_id': tid});
        });

        app.router.post('/teams/{id}/members', (Request req) async {
          final user = await _requireUser(app, runtime, req);
          final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
          await runtime.teams.addMember(
            teamId: tid,
            actingUserId: (user.getAuthIdentifier() as num).toInt(),
            memberUserId: req.integer('user_id', -1),
            role: req.string('role', 'editor'),
          );
          return JsonResponse({'added': true}, 201);
        });

        app.router.delete('/teams/{id}/members/{userId}', (Request req) async {
          final user = await _requireUser(app, runtime, req);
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
    });

    return runtime;
  }

  static void _registerApiRoutes(Application app, UiKitRuntime runtime) {
    app.router.middleware(['api']).group(() {
      app.router.post('/api/register', (Request req) async {
        final user = await _registerUserRecord(app, runtime, req);
        final uid = (user.getAuthIdentifier() as num).toInt();
        final token = await runtime.tokens.createToken(
          userId: uid,
          name: req.string('device_name', 'flutter-app'),
        );
        return JsonResponse({
          ...token,
          'user': _safeUserMap(user),
        }, 201);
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

        final user = _hydrateUser(row);
        final uid = (user.getAuthIdentifier() as num).toInt();
        if (runtime.enableTwoFactor && await runtime.twoFactor.isEnabled(uid)) {
          return JsonResponse({
            'two_factor': true,
            'challenge_token': _signTwoFactorChallengeToken(app, uid),
          });
        }

        final token = await runtime.tokens.createToken(
          userId: uid,
          name: req.string('device_name', 'flutter-app'),
        );
        return JsonResponse({
          ...token,
          'user': _safeUserMap(user),
        });
      });

      app.router.post('/api/two-factor-challenge', (Request req) async {
        final uid = _verifyTwoFactorChallengeToken(app, req.string('challenge_token'));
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
        final user = _hydrateUser(row);
        final token = await runtime.tokens.createToken(
          userId: uid,
          name: req.string('device_name', 'flutter-app'),
        );
        return JsonResponse({
          ...token,
          'user': _safeUserMap(user),
        });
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
        await _createPasswordResetToken(app, req.string('email'));
        return JsonResponse({'status': 'If your email exists, a reset link has been sent.'});
      });

      app.router.post('/api/reset-password', (Request req) async {
        await _consumePasswordResetToken(app, req);
        return JsonResponse({'status': 'Password reset successfully.'});
      });

      app.router.get('/api/user', (Request req) async {
        final user = await _requireApiUser(app, runtime, req);
        final uid = (user.getAuthIdentifier() as num).toInt();
        final pref = await app.db
            .connection()
            .table('user_preferences')
            .where('user_id', uid)
            .firstAsync();
        return JsonResponse({
          ..._safeUserMap(user),
          'appearance': pref?['appearance'] ?? 'system',
          'current_team_id': pref?['current_team_id'],
        });
      });

      app.router.patch('/api/settings/profile', (Request req) async {
        final user = await _requireApiUser(app, runtime, req);
        final updated = await _updateUserProfile(app, user, req);
        return JsonResponse({'updated': true, 'user': _safeUserMap(updated)});
      });

      app.router.delete('/api/settings/profile', (Request req) async {
        final user = await _requireApiUser(app, runtime, req);
        await _deleteUserProfile(app, user, req);
        return JsonResponse({'deleted': true});
      });

      app.router.put('/api/settings/password', (Request req) async {
        final user = await _requireApiUser(app, runtime, req);
        await _updateUserPassword(app, user, req);
        return JsonResponse({'updated': true});
      });

      app.router.get('/api/settings/appearance', (Request req) async {
        final user = await _requireApiUser(app, runtime, req);
        final uid = (user.getAuthIdentifier() as num).toInt();
        final pref = await app.db
            .connection()
            .table('user_preferences')
            .where('user_id', uid)
            .firstAsync();
        return JsonResponse({'appearance': pref?['appearance'] ?? 'system'});
      });

      app.router.put('/api/settings/appearance', (Request req) async {
        final user = await _requireApiUser(app, runtime, req);
        final appearance = await _updateUserAppearance(app, user, req);
        return JsonResponse({'appearance': appearance});
      });

      if (runtime.enableTwoFactor) {
        app.router.get('/api/settings/two-factor', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final enabled = await runtime.twoFactor.isEnabled(uid, requireConfirmed: false);
          final confirmed = await runtime.twoFactor.isEnabled(uid, requireConfirmed: true);
          return JsonResponse({
            'two_factor_enabled': confirmed,
            'requires_confirmation': enabled && !confirmed,
          });
        });

        app.router.post('/api/user/two-factor-authentication', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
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
          final user = await _requireApiUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final ok = await runtime.twoFactor.confirm(uid, req.string('code'));
          if (!ok) {
            throw HttpException(422, 'The provided two factor authentication code was invalid.');
          }
          return JsonResponse({'confirmed': true});
        });

        app.router.delete('/api/user/two-factor-authentication', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          await runtime.twoFactor.disable(uid);
          return JsonResponse({'disabled': true});
        });

        app.router.get('/api/user/two-factor-recovery-codes', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final codes = await runtime.twoFactor.getRecoveryCodes(uid);
          return JsonResponse({'recovery_codes': codes});
        });

        app.router.post('/api/user/two-factor-recovery-codes', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final codes = await runtime.twoFactor.regenerateRecoveryCodes(uid);
          return JsonResponse({'recovery_codes': codes});
        });
      }

      if (runtime.enableApiTokens) {
        app.router.get('/api/user/api-tokens', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final list = await runtime.tokens.listForUser(uid);
          return JsonResponse({'tokens': list});
        });

        app.router.post('/api/user/api-tokens', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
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
          final user = await _requireApiUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final tid = int.tryParse(req.routeParam('id') ?? '');
          if (tid == null) throw HttpException(400, 'Invalid token id.');
          await runtime.tokens.revokeToken(uid, tid);
          return JsonResponse({'deleted': true});
        });
      }

      if (runtime.enableTeams) {
        app.router.get('/api/teams', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
          final uid = (user.getAuthIdentifier() as num).toInt();
          final allTeams = await runtime.teams.allTeamsForUser(uid);
          return JsonResponse({'teams': allTeams});
        });

        app.router.post('/api/teams', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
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
          final user = await _requireApiUser(app, runtime, req);
          final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
          await runtime.teams.updateTeamName(
            tid,
            (user.getAuthIdentifier() as num).toInt(),
            req.string('name'),
          );
          return JsonResponse({'updated': true});
        });

        app.router.delete('/api/teams/{id}', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
          final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
          await runtime.teams.deleteTeam(tid, (user.getAuthIdentifier() as num).toInt());
          return JsonResponse({'deleted': true});
        });

        app.router.put('/api/current-team', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
          final tid = req.integer('team_id', -1);
          await runtime.teams.setCurrentTeam((user.getAuthIdentifier() as num).toInt(), tid);
          return JsonResponse({'current_team_id': tid});
        });

        app.router.post('/api/teams/{id}/members', (Request req) async {
          final user = await _requireApiUser(app, runtime, req);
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
          final user = await _requireApiUser(app, runtime, req);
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
    });
  }

  static Future<Authenticatable> _requireApiUser(
    Application app,
    UiKitRuntime runtime,
    Request req,
  ) async {
    final bearer = req.bearerToken();
    if (bearer != null) {
      final tok = await runtime.tokens.findValidToken(bearer);
      if (tok == null) throw AuthenticationException();
      final row = await app.db
          .connection()
          .table('users')
          .where('id', tok['tokenable_id'])
          .firstAsync();
      if (row == null) throw AuthenticationException();
      return _hydrateUser(row);
    }
    final user = req.user();
    if (user is! Authenticatable) throw AuthenticationException();
    return user;
  }

  static Future<User> _registerUserRecord(
    Application app,
    UiKitRuntime runtime,
    Request req,
  ) async {
    final v = app.validation.make(req.all(), {
      'name': 'required|string|max:255',
      'email': 'required|email|unique:users,email',
      'password': 'required|string|min:8|confirmed',
    });
    if (!await v.passes()) throw ValidationException(v);

    final now = DateTime.now().toIso8601String();
    final id = await app.db.connection().table('users').insertAsync({
      'name': req.string('name'),
      'email': req.string('email'),
      'password': app.hash.make(req.string('password')),
      'created_at': now,
      'updated_at': now,
    });
    if (runtime.enableTeams) {
      await runtime.teams.ensurePersonalTeam(id, req.string('name'));
    }
    final createdRow =
        await app.db.connection().table('users').where('id', id).firstAsync();
    return _hydrateUser(createdRow!);
  }

  static Future<void> _createPasswordResetToken(Application app, String email) async {
    final user = await app.db.connection().table('users').where('email', email).firstAsync();
    if (user == null) return;
    final plainToken = Str.random(64);
    final hashed = PersonalTokenService.hashToken(plainToken);
    await app.db.connection().table('password_reset_tokens').where('email', email).deleteAsync();
    await app.db.connection().table('password_reset_tokens').insertAsync({
      'email': email,
      'token': hashed,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  static Future<void> _consumePasswordResetToken(Application app, Request req) async {
    final v = app.validation.make(req.all(), {
      'token': 'required|string',
      'email': 'required|email',
      'password': 'required|string|min:8|confirmed',
    });
    if (!await v.passes()) throw ValidationException(v);

    final email = req.string('email');
    final tokenHash = PersonalTokenService.hashToken(req.string('token'));
    final resetRow = await app.db
        .connection()
        .table('password_reset_tokens')
        .where('email', email)
        .where('token', tokenHash)
        .firstAsync();
    if (resetRow == null) {
      throw HttpException(422, 'Invalid or expired password reset token.');
    }

    await app.db.connection().table('users').where('email', email).updateAsync({
      'password': app.hash.make(req.string('password')),
      'updated_at': DateTime.now().toIso8601String(),
    });
    await app.db.connection().table('password_reset_tokens').where('email', email).deleteAsync();
  }

  static Future<User> _updateUserProfile(
    Application app,
    Authenticatable user,
    Request req,
  ) async {
    final uid = (user.getAuthIdentifier() as num).toInt();
    final v = app.validation.make(req.all(), {
      'name': 'required|string|max:255',
      'email': 'required|email',
    });
    if (!await v.passes()) throw ValidationException(v);

    final nextEmail = req.string('email');
    final currentEmail = (user is User ? user.email : null) ?? '';
    await app.db.connection().table('users').where('id', uid).updateAsync({
      'name': req.string('name'),
      'email': nextEmail,
      if (nextEmail != currentEmail) 'email_verified_at': null,
      'updated_at': DateTime.now().toIso8601String(),
    });
    final row = await app.db.connection().table('users').where('id', uid).firstAsync();
    return _hydrateUser(row!);
  }

  static Future<void> _deleteUserProfile(
    Application app,
    Authenticatable user,
    Request req,
  ) async {
    final password = req.string('password');
    final storedHash = user.getAuthPassword() ?? '';
    if (password.isEmpty || !app.hash.check(password, storedHash)) {
      throw HttpException(422, 'The password does not match your current password.');
    }
    final uid = (user.getAuthIdentifier() as num).toInt();
    await app.db.connection().table('users').where('id', uid).deleteAsync();
  }

  static Future<void> _updateUserPassword(
    Application app,
    Authenticatable user,
    Request req,
  ) async {
    final v = app.validation.make(req.all(), {
      'current_password': 'required|string',
      'password': 'required|string|min:8|confirmed',
    });
    if (!await v.passes()) throw ValidationException(v);

    if (!app.hash.check(req.string('current_password'), user.getAuthPassword() ?? '')) {
      throw HttpException(422, 'The provided password does not match your current password.');
    }

    final uid = (user.getAuthIdentifier() as num).toInt();
    await app.db.connection().table('users').where('id', uid).updateAsync({
      'password': app.hash.make(req.string('password')),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  static Future<String> _updateUserAppearance(
    Application app,
    Authenticatable user,
    Request req,
  ) async {
    final appearance = req.string('appearance', 'system').toLowerCase();
    if (!_allowedAppearances.contains(appearance)) {
      throw HttpException(422, 'Invalid appearance theme [$appearance].');
    }
    final uid = (user.getAuthIdentifier() as num).toInt();
    final now = DateTime.now().toIso8601String();
    final existing = await app.db
        .connection()
        .table('user_preferences')
        .where('user_id', uid)
        .firstAsync();
    if (existing == null) {
      await app.db.connection().table('user_preferences').insertAsync({
        'user_id': uid,
        'appearance': appearance,
        'created_at': now,
        'updated_at': now,
      });
    } else {
      await app.db
          .connection()
          .table('user_preferences')
          .where('user_id', uid)
          .updateAsync({'appearance': appearance, 'updated_at': now});
    }
    return appearance;
  }

  static String _signTwoFactorChallengeToken(Application app, int userId) {
    final exp = DateTime.now().add(const Duration(minutes: 10)).millisecondsSinceEpoch ~/ 1000;
    final payload = base64Url.encode(utf8.encode(jsonEncode({'uid': userId, 'exp': exp})));
    final key = app.config.get<String>('app.key') ?? '';
    final secret = key.isNotEmpty ? key : PassportSigningFallback.ephemeral;
    final sig = Hmac(sha256, utf8.encode(secret)).convert(utf8.encode(payload)).toString();
    return '$payload.$sig';
  }

  static int? _verifyTwoFactorChallengeToken(Application app, String token) {
    final parts = token.split('.');
    if (parts.length != 2) return null;
    final key = app.config.get<String>('app.key') ?? '';
    final secret = key.isNotEmpty ? key : PassportSigningFallback.ephemeral;
    final expected = Hmac(sha256, utf8.encode(secret)).convert(utf8.encode(parts[0])).toString();
    if (!_constantTimeEquals(parts[1], expected)) return null;
    try {
      final decoded = jsonDecode(utf8.decode(base64Url.decode(parts[0]))) as Map<String, dynamic>;
      final exp = (decoded['exp'] as num?)?.toInt() ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (now > exp) return null;
      return (decoded['uid'] as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }

  static SessionStore? _session(Request req) =>
      req.session is SessionStore ? req.session as SessionStore : null;

  static User _hydrateUser(Map<String, dynamic> row) {
    return User()
      ..attributes.addAll(row)
      ..original.addAll(row)
      ..exists = true;
  }

  static SessionGuard _sessionGuard(Application app, Request req) {
    final store = _session(req) ?? app.session.driver();
    final provider = DatabaseUserProvider(
      app.db.connection(),
      app.hash,
      modelFactory: _hydrateUser,
    );
    return SessionGuard('web', provider, store);
  }

  static Future<Authenticatable?> _resolveUser(
    Application app,
    UiKitRuntime runtime,
    Request req,
  ) async {
    final direct = req.user();
    if (direct is Authenticatable) return direct;
    if (req.session is SessionStore) {
      final guard = _sessionGuard(app, req);
      final sessionUser = await guard.user();
      if (sessionUser != null) {
        req.userResolver = () => sessionUser;
        return sessionUser;
      }
    }
    return null;
  }

  static Future<Authenticatable> _requireUser(
    Application app,
    UiKitRuntime runtime,
    Request req,
  ) async {
    final user = await _resolveUser(app, runtime, req);
    if (user == null) {
      throw AuthenticationException('Unauthenticated.');
    }
    return user;
  }

  static Map<String, dynamic> _safeUserMap(Authenticatable user) {
    if (user is Arrayable) {
      final map = Map<String, dynamic>.from((user as Arrayable).toArray());
      map.remove('password');
      map.remove('remember_token');
      map.remove('two_factor_secret');
      map.remove('two_factor_recovery_codes');
      return map;
    }
    return {'id': user.getAuthIdentifier()};
  }

  static Future<Response> _renderPage(
    Application app,
    Request req,
    UiKitKind kit, {
    required String viewName,
    required String inertiaComponent,
    required String title,
    Map<String, dynamic> props = const {},
  }) async {
    if (kit.isInertia) {
      return Inertia.render(req, inertiaComponent, props, title);
    }
    final csrf = _session(req)?.token() ?? '';
    if (app.viewFinder.exists(viewName)) {
      final rendered = await app.view.make(viewName, {
        '_token': csrf,
        'title': title,
        ...props,
      }).render();
      return Response(rendered);
    }

    // Fallback self-contained semantic kit HTML (Tailwind / Flux / Bootstrap compatible)
    final safeTitle = _html.convert(title);
    final safeCsrf = _attr.convert(csrf);
    final safeKitLabel = _html.convert(kit.label);
    final propsJson = _html.convert(jsonEncode(props));
    final html = '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="csrf-token" content="$safeCsrf">
  <title>$safeTitle</title>
</head>
<body class="bg-zinc-50 dark:bg-zinc-950 text-zinc-900 dark:text-zinc-100 min-h-screen">
  <main class="max-w-md mx-auto p-6" data-kit="${_attr.convert(kit.id)}">
    <h1 class="text-2xl font-semibold mb-2">$safeTitle</h1>
    <p class="text-sm text-zinc-500 mb-4">$safeKitLabel</p>
    <input type="hidden" name="_token" value="$safeCsrf">
    <pre class="text-xs bg-zinc-100 dark:bg-zinc-900 p-3 rounded">$propsJson</pre>
  </main>
</body>
</html>''';
    return Response(html);
  }

  static String signEmailVerificationUrl(
    Application app, {
    required int userId,
    required String email,
  }) {
    final emailHash = sha1.convert(utf8.encode(email)).toString();
    final sig = _signEmailVerification(app, userId, emailHash);
    return '/verify-email/$userId/$emailHash?signature=$sig';
  }

  static String _signEmailVerification(Application app, int uid, String emailHash) {
    final key = app.config.get<String>('app.key') ?? '';
    final secret = key.isNotEmpty ? key : PassportSigningFallback.ephemeral;
    return Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode('$uid:$emailHash'))
        .toString();
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

class PassportSigningFallback {
  PassportSigningFallback._();
  static final String ephemeral = Str.random(64);
}
