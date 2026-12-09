import 'package:flutter/material.dart';

import '../../auth_controller.dart';
import '../../widgets/auth_card.dart';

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
  State<LaravelForgotPasswordScreen> createState() =>
      _LaravelForgotPasswordScreenState();
}

class _LaravelForgotPasswordScreenState
    extends State<LaravelForgotPasswordScreen> {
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
