import '../../illuminate/contracts/contracts.dart';
import '../../illuminate/foundation/foundation.dart';
import '../../illuminate/http/http.dart';
import '../../illuminate/validation/validation.dart';
import '../inertia/inertia_response.dart';
import 'routes_helpers.dart';
import 'ui_kit_kind.dart';
import 'ui_kit_runtime.dart';

/// Registers Jetstream API token and Teams management web routes.
void registerWebTeamsTokensRoutes(Application app, UiKitRuntime runtime, UiKitKind kit) {
  if (runtime.enableApiTokens) {
    app.router.get('/user/api-tokens', (Request req) async {
      final user = await requireWebUser(app, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final list = await runtime.tokens.listForUser(uid);
      return kit.isInertia && req.header('x-inertia') == 'true'
          ? Inertia.render(req, 'API/Index', {'tokens': list})
          : JsonResponse({'tokens': list});
    });

    app.router.post('/user/api-tokens', (Request req) async {
      final user = await requireWebUser(app, req);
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
      final user = await requireWebUser(app, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final tid = int.tryParse(req.routeParam('id') ?? '');
      if (tid == null) throw HttpException(400, 'Invalid token id.');
      await runtime.tokens.revokeToken(uid, tid);
      return JsonResponse({'deleted': true});
    });
  }

  if (runtime.enableTeams) {
    app.router.get('/teams', (Request req) async {
      final user = await requireWebUser(app, req);
      final uid = (user.getAuthIdentifier() as num).toInt();
      final allTeams = await runtime.teams.allTeamsForUser(uid);
      return JsonResponse({'teams': allTeams});
    });

    app.router.post('/teams', (Request req) async {
      final user = await requireWebUser(app, req);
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
      final user = await requireWebUser(app, req);
      final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
      await runtime.teams.updateTeamName(
        tid,
        (user.getAuthIdentifier() as num).toInt(),
        req.string('name'),
      );
      return JsonResponse({'updated': true});
    });

    app.router.delete('/teams/{id}', (Request req) async {
      final user = await requireWebUser(app, req);
      final tid = int.tryParse(req.routeParam('id') ?? '') ?? -1;
      await runtime.teams.deleteTeam(tid, (user.getAuthIdentifier() as num).toInt());
      return JsonResponse({'deleted': true});
    });

    app.router.put('/current-team', (Request req) async {
      final user = await requireWebUser(app, req);
      final tid = req.integer('team_id', -1);
      await runtime.teams.setCurrentTeam((user.getAuthIdentifier() as num).toInt(), tid);
      return JsonResponse({'current_team_id': tid});
    });

    app.router.post('/teams/{id}/members', (Request req) async {
      final user = await requireWebUser(app, req);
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
      final user = await requireWebUser(app, req);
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
