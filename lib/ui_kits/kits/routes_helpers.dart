import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../app/models/user.dart';
import '../../illuminate/auth/auth.dart';
import '../../illuminate/contracts/contracts.dart';
import '../../illuminate/foundation/foundation.dart';
import '../../illuminate/http/http.dart';
import '../../illuminate/session/session.dart';
import '../../illuminate/support/support.dart';
import '../../illuminate/validation/validation.dart';
import '../fortify/personal_token_service.dart';
import '../fortify/totp_authenticator.dart';
import '../inertia/inertia_response.dart';
import 'ui_kit_kind.dart';
import 'ui_kit_runtime.dart';

class PassportSigningFallback {
  PassportSigningFallback._();
  static final String ephemeral = Str.random(64);
}

const Set<String> allowedAppearances = {'light', 'dark', 'system'};
const HtmlEscape htmlEsc = HtmlEscape(HtmlEscapeMode.element);
const HtmlEscape attrEsc = HtmlEscape(HtmlEscapeMode.attribute);

SessionStore? sessionStore(Request req) =>
    req.session is SessionStore ? req.session as SessionStore : null;

User hydrateUiKitUser(Map<String, dynamic> row) {
  return User()
    ..attributes.addAll(row)
    ..original.addAll(row)
    ..exists = true;
}

SessionGuard buildSessionGuard(Application app, Request req) {
  final store = sessionStore(req) ?? app.session.driver();
  final provider = DatabaseUserProvider(
    app.db.connection(),
    app.hash,
    modelFactory: hydrateUiKitUser,
  );
  return SessionGuard('web', provider, store);
}

Future<Authenticatable?> resolveWebUser(Application app, Request req) async {
  final direct = req.user();
  if (direct is Authenticatable) return direct;
  if (req.session is SessionStore) {
    final guard = buildSessionGuard(app, req);
    final sessionUser = await guard.user();
    if (sessionUser != null) {
      req.userResolver = () => sessionUser;
      return sessionUser;
    }
  }
  return null;
}

Future<Authenticatable> requireWebUser(Application app, Request req) async {
  final user = await resolveWebUser(app, req);
  if (user == null) {
    throw AuthenticationException('Unauthenticated.');
  }
  return user;
}

Future<Authenticatable> requireApiUser(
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
    return hydrateUiKitUser(row);
  }
  final user = req.user();
  if (user is! Authenticatable) throw AuthenticationException();
  return user;
}

Map<String, dynamic> safeUserMap(Authenticatable user) {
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

Future<User> registerUserRecord(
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
  return hydrateUiKitUser(createdRow!);
}

Future<void> createPasswordResetToken(Application app, String email) async {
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

Future<void> consumePasswordResetToken(Application app, Request req) async {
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

Future<User> updateUserProfile(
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
  return hydrateUiKitUser(row!);
}

Future<void> deleteUserProfile(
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

Future<void> updateUserPassword(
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

Future<String> updateUserAppearance(
  Application app,
  Authenticatable user,
  Request req,
) async {
  final appearance = req.string('appearance', 'system').toLowerCase();
  if (!allowedAppearances.contains(appearance)) {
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

String _signingSecret(Application app) {
  final key = app.config.get<String>('app.key') ?? '';
  return key.isNotEmpty ? key : PassportSigningFallback.ephemeral;
}

String signTwoFactorChallengeToken(Application app, int userId) {
  final exp = DateTime.now().add(const Duration(minutes: 10)).millisecondsSinceEpoch ~/ 1000;
  final payload = base64Url.encode(utf8.encode(jsonEncode({'uid': userId, 'exp': exp})));
  final sig = Hmac(sha256, utf8.encode(_signingSecret(app)))
      .convert(utf8.encode(payload))
      .toString();
  return '$payload.$sig';
}

int? verifyTwoFactorChallengeToken(Application app, String token) {
  final parts = token.split('.');
  if (parts.length != 2) return null;
  final expected = Hmac(sha256, utf8.encode(_signingSecret(app)))
      .convert(utf8.encode(parts[0]))
      .toString();
  if (!constantTimeEquals(parts[1], expected)) return null;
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

String signEmailVerification(Application app, int uid, String emailHash) {
  return Hmac(sha256, utf8.encode(_signingSecret(app)))
      .convert(utf8.encode('$uid:$emailHash'))
      .toString();
}

Future<Response> renderUiKitPage(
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
  final csrf = sessionStore(req)?.token() ?? '';
  if (app.viewFinder.exists(viewName)) {
    final rendered = await app.view.make(viewName, {
      '_token': csrf,
      'title': title,
      ...props,
    }).render();
    return Response(rendered);
  }

  // Fallback self-contained semantic kit HTML (Tailwind / Flux / Bootstrap compatible)
  final safeTitle = htmlEsc.convert(title);
  final safeCsrf = attrEsc.convert(csrf);
  final safeKitLabel = htmlEsc.convert(kit.label);
  final propsJson = htmlEsc.convert(jsonEncode(props));
  final html = '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="csrf-token" content="$safeCsrf">
  <title>$safeTitle</title>
</head>
<body class="bg-zinc-50 dark:bg-zinc-950 text-zinc-900 dark:text-zinc-100 min-h-screen">
  <main class="max-w-md mx-auto p-6" data-kit="${attrEsc.convert(kit.id)}">
    <h1 class="text-2xl font-semibold mb-2">$safeTitle</h1>
    <p class="text-sm text-zinc-500 mb-4">$safeKitLabel</p>
    <input type="hidden" name="_token" value="$safeCsrf">
    <pre class="text-xs bg-zinc-100 dark:bg-zinc-900 p-3 rounded">$propsJson</pre>
  </main>
</body>
</html>''';
  return Response(html);
}
