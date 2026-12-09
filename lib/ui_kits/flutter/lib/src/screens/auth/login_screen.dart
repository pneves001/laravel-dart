import 'package:flutter/material.dart';

import '../../auth_controller.dart';
import '../../widgets/auth_card.dart';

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
                AuthErrorBanner(message: widget.auth.errorMessage!),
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
