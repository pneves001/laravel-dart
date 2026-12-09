import 'package:flutter/material.dart';

import '../../auth_controller.dart';
import '../../widgets/auth_card.dart';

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
                AuthErrorBanner(message: widget.auth.errorMessage!),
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
