import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/settings/auth_error_messages.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Change the account password after re-entering the current one.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.session, this.auth});

  final SessionState session;
  final AuthService? auth;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    AuthService? auth,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChangePasswordScreen(session: session, auth: auth),
      ),
    );
  }

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  static const _slot = 'change-password';

  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  late final AuthService _auth = widget.auth ?? AuthService();

  bool _busy = false;
  bool _obscure = true;
  bool _changed = false;
  String? _currentError;
  String? _nextError;

  FieldCheck get _nextCheck => InputValidators.newPassword(
        _next.text,
        email: widget.session.profile.email,
        currentPassword: _current.text,
      );

  FieldCheck get _confirmCheck =>
      InputValidators.confirmPassword(_confirm.text, _next.text);

  bool get _canSubmit =>
      !_busy &&
      !_changed &&
      _current.text.isNotEmpty &&
      _nextCheck.isOk &&
      _confirmCheck.isOk;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    InlineNoticeManager.instance.clear(_slot);
    super.dispose();
  }

  void _onEdited({bool current = false, bool next = false}) {
    setState(() {
      // Why: editing any field after success starts a new change.
      _changed = false;
      if (current) _currentError = null;
      if (next) _nextError = null;
    });
    InlineNoticeManager.instance.clear(_slot);
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final notices = InlineNoticeManager.instance;
    setState(() => _busy = true);
    notices.loading(_slot, 'Updating your password…');
    try {
      await _auth.changePassword(
        session: widget.session,
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      if (!mounted) return;
      setState(() {
        _changed = true;
        _current.clear();
        _next.clear();
        _confirm.clear();
      });
      notices.success(_slot, 'Password updated. Use it next time you sign in.');
    } catch (e) {
      debugPrint('change_password_failed: $e');
      if (!mounted) return;
      final info = describeAuthError(e);
      notices.clear(_slot);
      setState(() {
        switch (info.target) {
          case AuthErrorTarget.currentPassword:
            _currentError = info.message;
          case AuthErrorTarget.newPassword:
            _nextError = info.message;
          case AuthErrorTarget.newEmail:
          case AuthErrorTarget.general:
            break;
        }
      });
      if (info.target == AuthErrorTarget.general) {
        notices.error(_slot, info.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendReset() async {
    final notices = InlineNoticeManager.instance;
    final email = widget.session.profile.email;
    if (email.trim().isEmpty) {
      notices.error(_slot, 'No email is registered on this account.');
      return;
    }
    setState(() => _busy = true);
    notices.loading(_slot, 'Sending reset email…');
    try {
      await _auth.sendPasswordReset(email);
      if (mounted) {
        notices.success(_slot, 'Reset link sent to $email.');
      }
    } catch (e) {
      debugPrint('password_reset_failed: $e');
      if (mounted) notices.error(_slot, describeAuthError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _visibilityToggle() => IconButton(
        tooltip: _obscure ? 'Show passwords' : 'Hide passwords',
        onPressed: () => setState(() => _obscure = !_obscure),
        icon: AppIcon(
          _obscure ? GudgideIcon.visibilityOn : GudgideIcon.visibilityOff,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final enabled = !_busy;

    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(
              'Use at least 8 characters with a letter and a number.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            ValidatedTextField(
              fieldKey: const Key('change-password-current'),
              controller: _current,
              label: 'Current password',
              validator: InputValidators.currentPassword,
              enabled: enabled,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              // Why: plain text keyboard so 123 → #+= shows symbols on iOS.
              keyboardType: TextInputType.text,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.next,
              errorOverride: _currentError,
              onChanged: (_) => _onEdited(current: true),
              suffixIcon: _visibilityToggle(),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: enabled ? _sendReset : null,
                child: const Text('Forgot current password?'),
              ),
            ),
            const SizedBox(height: 8),
            ValidatedTextField(
              fieldKey: const Key('change-password-new'),
              controller: _next,
              label: 'New password',
              validator: (_) => _nextCheck,
              enabled: enabled,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.text,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              errorOverride: _nextError,
              onChanged: (_) => _onEdited(next: true),
            ),
            const SizedBox(height: 16),
            ValidatedTextField(
              fieldKey: const Key('change-password-confirm'),
              controller: _confirm,
              label: 'Confirm new password',
              validator: (_) => _confirmCheck,
              enabled: enabled,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.text,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              onChanged: (_) => _onEdited(),
              onSubmitted: (_) => _submit(),
            ),
            InlineNoticeHost(slotId: _slot),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _canSubmit ? _submit : null,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(
                _busy
                    ? 'Updating…'
                    : _changed
                        ? 'Password updated'
                        : 'Update password',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
