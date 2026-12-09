import 'package:flutter/material.dart';

import '../../auth_controller.dart';
import '../../widgets/auth_card.dart';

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
                AuthErrorBanner(message: widget.auth.errorMessage!),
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
