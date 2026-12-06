import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/settings/auth_error_messages.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/change_policy_note.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Change the sign-in email: password re-auth, then a verification link to the
/// NEW address. The old email keeps working until the link is opened.
class ChangeEmailScreen extends StatefulWidget {
  const ChangeEmailScreen({super.key, required this.session, this.auth});

  final SessionState session;
  final AuthService? auth;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    AuthService? auth,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChangeEmailScreen(session: session, auth: auth),
      ),
    );
  }

  @override
  State<ChangeEmailScreen> createState() => _ChangeEmailScreenState();
}

class _ChangeEmailScreenState extends State<ChangeEmailScreen> {
  static const _slot = 'change-email';

  final _email = TextEditingController();
  final _password = TextEditingController();
  late final AuthService _auth = widget.auth ?? AuthService();

  bool _busy = false;
  bool _obscure = true;
  String? _sentTo;
  String? _emailError;
  String? _passwordError;

  ChangeDecision get _decision => ProfileChangePolicy.evaluate(
        ProfileField.email,
        widget.session.profile,
      );

  FieldCheck get _emailCheck {
    final base = InputValidators.email(_email.text);
    if (!base.isOk) return base;
    final next = InputValidators.normalizeEmail(_email.text);
    if (next == widget.session.profile.email.trim().toLowerCase()) {
      return const FieldCheck.error('That is already your email');
    }
    return base;
  }

  bool get _awaitingVerification => _sentTo != null;

  bool get _canSend =>
      !_busy &&
      _decision.allowed &&
      _emailCheck.isOk &&
      _password.text.isNotEmpty &&
      InputValidators.normalizeEmail(_email.text) != _sentTo;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    InlineNoticeManager.instance.clear(_slot);
    super.dispose();
  }

  void _onEdited({bool email = false, bool password = false}) {
    setState(() {
      if (email) _emailError = null;
      if (password) _passwordError = null;
    });
    InlineNoticeManager.instance.clear(_slot);
  }

  Future<void> _send() async {
    if (!_canSend) return;
    final notices = InlineNoticeManager.instance;
    final target = InputValidators.normalizeEmail(_email.text);
    setState(() => _busy = true);
    notices.loading(_slot, 'Sending verification link…');
    try {
      await _auth.requestEmailChange(
        session: widget.session,
        newEmail: target,
        password: _password.text,
      );
      if (!mounted) return;
      setState(() {
        _sentTo = target;
        _password.clear();
      });
      notices.success(
        _slot,
        'Check $target and open the link to finish. Your sign-in email stays '
        'the same until you do.',
        autoDismiss: const Duration(seconds: 12),
      );
    } catch (e) {
      debugPrint('change_email_failed: $e');
      if (!mounted) return;
      final info = describeAuthError(e);
      notices.clear(_slot);
      setState(() {
        switch (info.target) {
          case AuthErrorTarget.currentPassword:
            _passwordError = info.message;
          case AuthErrorTarget.newEmail:
            _emailError = info.message;
          case AuthErrorTarget.newPassword:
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

  Future<void> _checkVerified() async {
    final notices = InlineNoticeManager.instance;
    setState(() => _busy = true);
    notices.loading(_slot, 'Checking your email…');
    try {
      final changed = await _auth.syncEmailFromAuth(widget.session);
      if (!mounted) return;
      if (changed) {
        notices.success(
          _slot,
          'Your email is now ${widget.session.profile.email}.',
        );
        setState(() => _sentTo = null);
      } else {
        notices.info(
          _slot,
          'Not verified yet — open the link we emailed, then check again.',
        );
      }
    } catch (e) {
      debugPrint('check_email_verified_failed: $e');
      if (mounted) {
        notices.error(_slot, 'Could not check right now. Try again shortly.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final decision = _decision;
    final current = widget.session.profile.email;

    return Scaffold(
      appBar: AppBar(title: const Text('Change email')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text('Current email', style: textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              current.isEmpty ? 'Not set' : current,
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            if (!decision.allowed) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppIcon(GudgideIcon.lock, size: 20, color: scheme.onSecondaryContainer),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          decision.reason ?? 'Email cannot be changed right now.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            ValidatedTextField(
              fieldKey: const Key('change-email-new'),
              controller: _email,
              label: 'New email',
              validator: (_) => _emailCheck,
              enabled: decision.allowed && !_busy,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              errorOverride: _emailError,
              onChanged: (_) => _onEdited(email: true),
            ),
            const SizedBox(height: 16),
            ValidatedTextField(
              fieldKey: const Key('change-email-password'),
              controller: _password,
              label: 'Current password',
              helperText: 'We ask again to confirm it is you.',
              validator: InputValidators.currentPassword,
              enabled: decision.allowed && !_busy,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.text,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              errorOverride: _passwordError,
              onChanged: (_) => _onEdited(password: true),
              onSubmitted: (_) => _send(),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: AppIcon(
                  _obscure ? GudgideIcon.visibilityOn : GudgideIcon.visibilityOff,
                ),
              ),
            ),
            InlineNoticeHost(slotId: _slot),
            if (decision.allowed && !_awaitingVerification)
              const ChangePolicyNote(field: ProfileField.email),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _canSend ? _send : null,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(
                _busy
                    ? 'Working…'
                    : _awaitingVerification &&
                            InputValidators.normalizeEmail(_email.text) == _sentTo
                        ? 'Link sent'
                        : 'Send verification link',
              ),
            ),
            if (_awaitingVerification) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _busy ? null : _checkVerified,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('I have verified — check now'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
