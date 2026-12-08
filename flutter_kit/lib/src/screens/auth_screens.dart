import 'package:flutter/material.dart';

import '../auth_controller.dart';

/// Centered responsive card wrapper shared across Laravel auth views.
class LaravelAuthCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const LaravelAuthCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.65),
                            ),
                      ),
                      const SizedBox(height: 20),
                      child,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Login screen with field validation errors & automatic 2FA challenge transition.
class LaravelLoginScreen extends StatefulWidget {
  final LaravelAuthController auth;
  final VoidCallback? onRegisterTap;
  final VoidCallback? onForgotPasswordTap;

  const LaravelLoginScreen({
    super.key,
    required this.auth,
    this.onRegisterTap,
    this.onForgotPasswordTap,
  });

  @override
  State<LaravelLoginScreen> createState() => _LaravelLoginScreenState();
}

class _LaravelLoginScreenState extends State<LaravelLoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    await widget.auth.login(
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.auth,
      builder: (context, _) {
        return LaravelAuthCard(
          title: 'Log in to your account',
          subtitle: 'Enter your email and password below to log in',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.auth.errorMessage != null) ...[
                _ErrorBanner(message: widget.auth.errorMessage!),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const ValueKey('login_email'),
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Email address',
                  errorText: widget.auth.fieldError('email'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('login_password'),
                controller: _passwordCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Password',
                  errorText: widget.auth.fieldError('password'),
                ),
                onSubmitted: (_) => _submit(),
              ),
              if (widget.onForgotPasswordTap != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: widget.auth.isBusy ? null : widget.onForgotPasswordTap,
                    child: const Text('Forgot password?'),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('login_submit'),
                onPressed: widget.auth.isBusy ? null : _submit,
                child: widget.auth.isBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Log in'),
              ),
              if (widget.onRegisterTap != null) ...[
                const SizedBox(height: 12),
                TextButton(
                  key: const ValueKey('goto_register'),
                  onPressed: widget.auth.isBusy ? null : widget.onRegisterTap,
                  child: const Text("Don't have an account? Sign up"),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Registration screen for creating a new user account & personal team.
class LaravelRegisterScreen extends StatefulWidget {
  final LaravelAuthController auth;
  final VoidCallback? onLoginTap;

  const LaravelRegisterScreen({
    super.key,
    required this.auth,
    this.onLoginTap,
  });

  @override
  State<LaravelRegisterScreen> createState() => _LaravelRegisterScreenState();
}

class _LaravelRegisterScreenState extends State<LaravelRegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    await widget.auth.register(
      name: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
      passwordConfirmation: _confirmCtrl.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.auth,
      builder: (context, _) {
        return LaravelAuthCard(
          title: 'Create an account',
          subtitle: 'Enter your details below to create your account',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.auth.errorMessage != null) ...[
                _ErrorBanner(message: widget.auth.errorMessage!),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const ValueKey('register_name'),
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Name',
                  errorText: widget.auth.fieldError('name'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('register_email'),
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Email address',
                  errorText: widget.auth.fieldError('email'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('register_password'),
                controller: _passwordCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Password',
                  errorText: widget.auth.fieldError('password'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('register_password_confirmation'),
                controller: _confirmCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirm password'),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 18),
              FilledButton(
                key: const ValueKey('register_submit'),
                onPressed: widget.auth.isBusy ? null : _submit,
                child: const Text('Create account'),
              ),
              if (widget.onLoginTap != null) ...[
                const SizedBox(height: 12),
                TextButton(
                  key: const ValueKey('goto_login'),
                  onPressed: widget.auth.isBusy ? null : widget.onLoginTap,
                  child: const Text('Already have an account? Log in'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Forgot-password email request screen.
class LaravelForgotPasswordScreen extends StatefulWidget {
  final LaravelAuthController auth;
  final VoidCallback? onBackToLogin;

  const LaravelForgotPasswordScreen({
    super.key,
    required this.auth,
    this.onBackToLogin,
  });

  @override
  State<LaravelForgotPasswordScreen> createState() => _LaravelForgotPasswordScreenState();
}

class _LaravelForgotPasswordScreenState extends State<LaravelForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  String? _statusMessage;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    try {
      final msg = await widget.auth.client.forgotPassword(_emailCtrl.text.trim());
      if (mounted) setState(() => _statusMessage = msg);
    } catch (e) {
      if (mounted) setState(() => _statusMessage = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return LaravelAuthCard(
      title: 'Forgot password',
      subtitle: 'Enter your email to receive a password reset link',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_statusMessage != null) ...[
            Text(_statusMessage!, style: const TextStyle(color: Colors.green)),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email address'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submit,
            child: const Text('Email password reset link'),
          ),
          if (widget.onBackToLogin != null)
            TextButton(
              onPressed: widget.onBackToLogin,
              child: const Text('Back to log in'),
            ),
        ],
      ),
    );
  }
}

/// Two-Factor Challenge screen supporting both 6-digit TOTP codes and recovery codes.
class LaravelTwoFactorChallengeScreen extends StatefulWidget {
  final LaravelAuthController auth;

  const LaravelTwoFactorChallengeScreen({super.key, required this.auth});

  @override
  State<LaravelTwoFactorChallengeScreen> createState() =>
      _LaravelTwoFactorChallengeScreenState();
}

class _LaravelTwoFactorChallengeScreenState
    extends State<LaravelTwoFactorChallengeScreen> {
  final _codeCtrl = TextEditingController();
  bool _useRecovery = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final val = _codeCtrl.text.trim();
    await widget.auth.verifyTwoFactor(
      code: _useRecovery ? null : val,
      recoveryCode: _useRecovery ? val : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.auth,
      builder: (context, _) {
        return LaravelAuthCard(
          title: 'Two-factor confirmation',
          subtitle: _useRecovery
              ? 'Confirm access by entering one of your emergency recovery codes.'
              : 'Enter the authentication code provided by your authenticator app.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.auth.errorMessage != null) ...[
                _ErrorBanner(message: widget.auth.errorMessage!),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const ValueKey('two_factor_input'),
                controller: _codeCtrl,
                decoration: InputDecoration(
                  labelText: _useRecovery ? 'Recovery code' : 'Authentication code',
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('two_factor_submit'),
                onPressed: widget.auth.isBusy ? null : _submit,
                child: const Text('Continue'),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const ValueKey('two_factor_toggle_recovery'),
                onPressed: () {
                  _codeCtrl.clear();
                  setState(() => _useRecovery = !_useRecovery);
                },
                child: Text(
                  _useRecovery ? 'Use an authentication code' : 'Use a recovery code',
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        message,
        style: TextStyle(color: scheme.onErrorContainer, fontSize: 13),
      ),
    );
  }
}
