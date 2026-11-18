import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/settings/auth_error_messages.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Full-screen confirm + password re-auth before scheduling account deletion.
///
/// Why: UK GDPR / ISO flow requires verified intent (not a stolen unlocked
/// session) and transparent copy about the 30-day grace + anonymization.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({
    super.key,
    required this.session,
    this.auth,
  });

  final SessionState session;
  final AuthService? auth;

  /// Returns true when deletion was scheduled and the caller should sign out.
  static Future<bool> open(
    BuildContext context, {
    required SessionState session,
    AuthService? auth,
  }) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DeleteAccountScreen(
          session: session,
          auth: auth,
        ),
      ),
    );
    return result == true;
  }

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _passwordController = TextEditingController();
  late final AuthService _auth = widget.auth ?? AuthService();
  bool _submitting = false;
  bool _obscure = true;
  String? _error;

  static const _transparencyCopy =
      'When you delete your account, your personal information, uploaded '
      'documents, and login details will be permanently erased after a 30-day '
      'grace period. To preserve the flow of community conversations, your past '
      'group chat messages and timeline milestones will remain visible but will '
      'be permanently anonymized and detached from your identity.';

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_submitting) return;
    final password = _passwordController.text;
    if (password.isEmpty) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _auth.requestAccountDeletion(
        session: widget.session,
        password: password,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = _friendlyError(e);
      });
    }
  }

  String _friendlyError(Object e) {
    final info = describeAuthError(e);
    return info.target == AuthErrorTarget.general &&
            info.message == 'Something went wrong. Please try again.'
        ? 'Could not schedule deletion. Please try again.'
        : info.message;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final email = widget.session.profile.email;

    return Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(
              'This starts a 30-day grace period',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              _transparencyCopy,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
            ),
            const SizedBox(height: 20),
            Text(
              'Log back in any time within 30 days to cancel. After that, '
              'deletion cannot be undone.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 28),
            if (email.isNotEmpty)
              Text(
                'Re-enter the password for $email',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            if (email.isEmpty)
              Text(
                'Re-enter your password',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            const SizedBox(height: 8),
            ValidatedTextField(
              controller: _passwordController,
              label: 'Password',
              validator: InputValidators.currentPassword,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              enabled: !_submitting,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              errorOverride: _error,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _confirm(),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: AppIcon(
                  _obscure ? GudgideIcon.visibilityOn : GudgideIcon.visibilityOff,
                ),
              ),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _submitting || _passwordController.text.isEmpty
                  ? null
                  : _confirm,
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
                minimumSize: const Size.fromHeight(48),
              ),
              child: _submitting
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: scheme.onError,
                      ),
                    )
                  : const Text('Delete my account'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _submitting
                  ? null
                  : () => Navigator.of(context).pop(false),
              child: const Text('Keep my account'),
            ),
          ],
        ),
      ),
    );
  }
}
