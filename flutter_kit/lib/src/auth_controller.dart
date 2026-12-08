import 'package:flutter/material.dart';

import 'client.dart';
import 'theme.dart';

enum LaravelAuthStatus {
  unknown,
  unauthenticated,
  twoFactorRequired,
  authenticated,
}

/// Reactive state controller managing authentication, teams, 2FA, and appearance theme.
class LaravelAuthController extends ChangeNotifier {
  final LaravelClient client;

  LaravelAuthStatus status = LaravelAuthStatus.unauthenticated;
  LaravelUser? user;
  List<LaravelTeam> teams = const [];
  ThemeMode themeMode = ThemeMode.system;
  bool isBusy = false;
  String? errorMessage;
  Map<String, List<String>> fieldErrors = const {};
  String? _pendingChallengeToken;

  LaravelAuthController(this.client);

  String? fieldError(String field) {
    final list = fieldErrors[field];
    return (list != null && list.isNotEmpty) ? list.first : null;
  }

  void clearErrors() {
    errorMessage = null;
    fieldErrors = const {};
    notifyListeners();
  }

  Future<void> initialize() async {
    final token = await client.tokenStore.read();
    if (token == null || token.isEmpty) {
      status = LaravelAuthStatus.unauthenticated;
      notifyListeners();
      return;
    }
    status = LaravelAuthStatus.unknown;
    notifyListeners();
    try {
      final fetched = await client.currentUser();
      user = fetched;
      themeMode = LaravelTheme.parseThemeMode(fetched.appearance);
      status = LaravelAuthStatus.authenticated;
      await refreshTeams();
    } catch (_) {
      await client.tokenStore.clear();
      user = null;
      status = LaravelAuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    return _runGuarded(() async {
      user = await client.register(
        name: name,
        email: email,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
      themeMode = LaravelTheme.parseThemeMode(user?.appearance);
      status = LaravelAuthStatus.authenticated;
      await refreshTeams();
    });
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    return _runGuarded(() async {
      final res = await client.login(email: email, password: password);
      if (res.requiresTwoFactor) {
        _pendingChallengeToken = res.challengeToken;
        status = LaravelAuthStatus.twoFactorRequired;
        return;
      }
      user = res.user;
      themeMode = LaravelTheme.parseThemeMode(user?.appearance);
      status = LaravelAuthStatus.authenticated;
      await refreshTeams();
    });
  }

  Future<bool> verifyTwoFactor({String? code, String? recoveryCode}) async {
    final challenge = _pendingChallengeToken;
    if (challenge == null || challenge.isEmpty) {
      errorMessage = 'No active two-factor challenge.';
      notifyListeners();
      return false;
    }
    return _runGuarded(() async {
      user = await client.verifyTwoFactorChallenge(
        challengeToken: challenge,
        code: code,
        recoveryCode: recoveryCode,
      );
      _pendingChallengeToken = null;
      themeMode = LaravelTheme.parseThemeMode(user?.appearance);
      status = LaravelAuthStatus.authenticated;
      await refreshTeams();
    });
  }

  Future<void> logout() async {
    isBusy = true;
    notifyListeners();
    try {
      await client.logout();
    } finally {
      user = null;
      teams = const [];
      _pendingChallengeToken = null;
      status = LaravelAuthStatus.unauthenticated;
      isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> updateProfile({
    required String name,
    required String email,
  }) async {
    return _runGuarded(() async {
      user = await client.updateProfile(name: name, email: email);
    });
  }

  Future<bool> updatePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    return _runGuarded(() async {
      await client.updatePassword(
        currentPassword: currentPassword,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
    });
  }

  Future<bool> updateAppearance(String appearance) async {
    themeMode = LaravelTheme.parseThemeMode(appearance);
    notifyListeners();
    return _runGuarded(() async {
      final saved = await client.updateAppearance(appearance);
      themeMode = LaravelTheme.parseThemeMode(saved);
    });
  }

  Future<void> refreshTeams() async {
    try {
      teams = await client.listTeams();
    } catch (_) {
      teams = const [];
    }
    notifyListeners();
  }

  Future<bool> createTeam(String name) async {
    return _runGuarded(() async {
      await client.createTeam(name);
      await refreshTeams();
      user = await client.currentUser();
    });
  }

  Future<bool> switchTeam(int teamId) async {
    return _runGuarded(() async {
      await client.switchCurrentTeam(teamId);
      user = await client.currentUser();
    });
  }

  Future<bool> _runGuarded(Future<void> Function() action) async {
    isBusy = true;
    errorMessage = null;
    fieldErrors = const {};
    notifyListeners();
    try {
      await action();
      return true;
    } on LaravelValidationException catch (ve) {
      errorMessage = ve.message;
      fieldErrors = ve.errors;
      return false;
    } on LaravelHttpException catch (he) {
      errorMessage = he.message;
      return false;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }
}
