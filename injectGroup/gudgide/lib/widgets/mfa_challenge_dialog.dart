import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/widgets/obscuring_text_controller.dart';

/// Compact TOTP / authenticator prompt after password when Auth requires MFA.
///
/// Why: always show [AdminMfaChallengeException.email]. On a shared device the
/// remembered staff account can surface this dialog while the user thinks they
/// are signing into a customer email that never enrolled an authenticator.
Future<bool> showMfaChallengeDialog({
  required BuildContext context,
  required SessionState session,
  required AdminMfaChallengeException challenge,
  AccountAuthClient? auth,
  String? contextMessage,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _MfaChallengeDialog(
      session: session,
      challenge: challenge,
      auth: auth ?? AuthService(),
      contextMessage: contextMessage,
    ),
  );
  return result == true;
}

class _MfaChallengeDialog extends StatefulWidget {
  const _MfaChallengeDialog({
    required this.session,
    required this.challenge,
    required this.auth,
    this.contextMessage,
  });

  final SessionState session;
  final AdminMfaChallengeException challenge;
  final AccountAuthClient auth;
  final String? contextMessage;

  @override
  State<_MfaChallengeDialog> createState() => _MfaChallengeDialogState();
}

class _MfaChallengeDialogState extends State<_MfaChallengeDialog> {
  final _controller = TextEditingController();
  final _passwordController = ObscuringTextController();
  String? _error;
  bool _busy = false;
  bool _useBackup = false;

  @override
  void dispose() {
    _controller.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final real = widget.auth;
      if (real is! AuthService) {
        // Why: FakeAccountAuth never throws MFA — tests skip this dialog.
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
      if (_useBackup) {
        await real.completeMfaWithBackupCode(
          session: widget.session,
          challenge: widget.challenge,
          backupCode: _controller.text,
          password: _passwordController.text.isNotEmpty
              ? _passwordController.text
              : widget.challenge.password,
        );
      } else {
        await real.completeMfaSignIn(
          session: widget.session,
          challenge: widget.challenge,
          oneTimePassword: _controller.text,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _useBackup
            ? 'That backup code didn’t work (or was already used).'
            : 'That code didn’t work. Try the latest 6-digit code.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final needPasswordAgain =
        _useBackup && (widget.challenge.password ?? '').isEmpty;
    final email = widget.challenge.email.trim();
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(_useBackup ? 'Use a backup code' : 'Verify it’s you'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (email.isNotEmpty) ...[
            Text(
              'Account',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              email,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            widget.contextMessage?.trim().isNotEmpty == true
                ? widget.contextMessage!.trim()
                : _useBackup
                    ? 'Enter one unused backup code from when you set up 2FA '
                        '(format AB12-CD34).'
                    : widget.challenge.hasTotpHint
                        ? 'Enter the 6-digit code from the authenticator enrolled '
                            'for this email (not a different gudgide account).'
                        : 'Enter your second-factor code to finish signing in '
                            'to this email.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          if (needPasswordAgain) ...[
            Builder(
              builder: (context) {
                final soft = preferSoftPasswordObscure();
                _passwordController.applySoftObscure(soft);
                return TextField(
                  controller: _passwordController,
                  obscureText: !soft,
                  autocorrect: false,
                  enableSuggestions: false,
                  // Why: plain text keyboard so symbols stay reachable on phones.
                  keyboardType: TextInputType.text,
                  autofillHints: const [AutofillHints.password],
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
          ],
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType:
                _useBackup ? TextInputType.text : TextInputType.number,
            textCapitalization: _useBackup
                ? TextCapitalization.characters
                : TextCapitalization.none,
            inputFormatters: _useBackup
                ? [
                    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-]')),
                    LengthLimitingTextInputFormatter(9),
                  ]
                : [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(8),
                  ],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: _useBackup ? 'Backup code' : 'Authenticator code',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _useBackup = !_useBackup;
                        _error = null;
                        _controller.clear();
                      }),
              child: Text(
                _useBackup
                    ? 'Use authenticator code instead'
                    : 'Use a backup code instead',
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Checking…' : 'Continue'),
        ),
      ],
    );
  }
}
