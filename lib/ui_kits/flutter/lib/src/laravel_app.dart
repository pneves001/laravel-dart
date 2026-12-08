import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'auth_controller.dart';
import 'client.dart';
import 'reverb_client.dart';
import 'screens/auth_screens.dart';
import 'screens/settings_screens.dart';
import 'theme.dart';

enum _GuestView { login, register, forgotPassword }

/// Drop-in full-stack Flutter application shell wired to a `laravel-dart` backend.
class LaravelApp extends StatefulWidget {
  final String title;
  final String baseUrl;
  final String? reverbHost;
  final int reverbPort;
  final String? reverbAppKey;
  final http.Client? httpClient;
  final TokenStore? tokenStore;
  final List<LaravelNavPage> extraPages;
  final Widget Function(
    BuildContext context,
    LaravelAuthController auth,
    LaravelReverbClient? reverb,
  )? authenticatedBuilder;

  const LaravelApp({
    super.key,
    this.title = 'Laravel Dart',
    required this.baseUrl,
    this.reverbHost,
    this.reverbPort = 8080,
    this.reverbAppKey,
    this.httpClient,
    this.tokenStore,
    this.extraPages = const [],
    this.authenticatedBuilder,
  });

  @override
  State<LaravelApp> createState() => _LaravelAppState();
}

class _LaravelAppState extends State<LaravelApp> {
  late final LaravelClient _client;
  late final LaravelAuthController _auth;
  LaravelReverbClient? _reverb;
  _GuestView _guestView = _GuestView.login;

  @override
  void initState() {
    super.initState();
    _client = LaravelClient(
      baseUrl: widget.baseUrl,
      httpClient: widget.httpClient,
      tokenStore: widget.tokenStore,
    );
    _auth = LaravelAuthController(_client)
      ..addListener(_handleAuthChange)
      ..initialize();

    if (widget.reverbHost != null && widget.reverbAppKey != null) {
      _reverb = LaravelReverbClient(
        host: widget.reverbHost!,
        port: widget.reverbPort,
        appKey: widget.reverbAppKey!,
      );
    }
  }

  void _handleAuthChange() {
    if (_auth.status == LaravelAuthStatus.authenticated &&
        _guestView != _GuestView.login) {
      _guestView = _GuestView.login;
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_handleAuthChange);
    _auth.dispose();
    _client.dispose();
    _reverb?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        final Widget home;
        switch (_auth.status) {
          case LaravelAuthStatus.unknown:
            home = const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          case LaravelAuthStatus.twoFactorRequired:
            home = LaravelTwoFactorChallengeScreen(auth: _auth);
          case LaravelAuthStatus.authenticated:
            home = widget.authenticatedBuilder != null
                ? widget.authenticatedBuilder!(context, _auth, _reverb)
                : LaravelDashboardShell(
                    auth: _auth,
                    title: widget.title,
                    extraPages: widget.extraPages,
                  );
          case LaravelAuthStatus.unauthenticated:
            switch (_guestView) {
              case _GuestView.login:
                home = LaravelLoginScreen(
                  auth: _auth,
                  onRegisterTap: () {
                    _auth.clearErrors();
                    setState(() => _guestView = _GuestView.register);
                  },
                  onForgotPasswordTap: () {
                    _auth.clearErrors();
                    setState(() => _guestView = _GuestView.forgotPassword);
                  },
                );
              case _GuestView.register:
                home = LaravelRegisterScreen(
                  auth: _auth,
                  onLoginTap: () {
                    _auth.clearErrors();
                    setState(() => _guestView = _GuestView.login);
                  },
                );
              case _GuestView.forgotPassword:
                home = LaravelForgotPasswordScreen(
                  auth: _auth,
                  onBackToLogin: () {
                    _auth.clearErrors();
                    setState(() => _guestView = _GuestView.login);
                  },
                );
            }
        }

        return MaterialApp(
          title: widget.title,
          debugShowCheckedModeBanner: false,
          theme: LaravelTheme.light(),
          darkTheme: LaravelTheme.dark(),
          themeMode: _auth.themeMode,
          home: home,
        );
      },
    );
  }
}
