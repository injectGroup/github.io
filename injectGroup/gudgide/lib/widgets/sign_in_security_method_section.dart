import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/sign_in_security_method.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/sign_in_security_service.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Either/or Email OTP ↔ authenticator picker with a full confirmed switch.
///
/// Used from member Settings and Staff Settings → Security.
class SignInSecurityMethodSection extends StatefulWidget {
  const SignInSecurityMethodSection({
    super.key,
    required this.session,
    this.dense = false,
    this.onChanged,
  });

  final SessionState session;
  final bool dense;
  final VoidCallback? onChanged;

  @override
  State<SignInSecurityMethodSection> createState() =>
      _SignInSecurityMethodSectionState();
}

class _SignInSecurityMethodSectionState
    extends State<SignInSecurityMethodSection> {
  final _security = SignInSecurityService();
  final _auth = AuthService();
  bool _busy = false;

  SessionState get session => widget.session;

  SignInSecurityMethod get _active =>
      resolveSignInSecurityMethod(
        stored: session.profile.signInSecurityMethod.name,
        emailLoginOtpEnabled: session.profile.emailLoginOtpEnabled,
      );

  Future<void> _select(SignInSecurityMethod next) async {
    if (_busy) return;
    final current = _active;
    if (next == current) return;

    if (next.requiresVerifiedEmail && !session.profile.emailVerified) {
      _snack('Verify your email first to turn this on.');
      return;
    }

    final confirmed = await _confirmSwitch(from: current, to: next);
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      if (next == SignInSecurityMethod.none) {
        await _disableAll();
      } else if (next == SignInSecurityMethod.emailOtp) {
        await _enableEmailOtp(from: current);
      } else {
        await _enableAuthenticator(from: current);
      }
      widget.onChanged?.call();
      if (mounted) {
        _snack('Sign-in security updated to ${next.settingsLabel}.');
      }
    } catch (e) {
      debugPrint('sign_in_security_select_failed: $e');
      if (!mounted) return;
      if (e is _Cancelled) {
        _snack('Cancelled — previous security kept.');
      } else {
        _snack(_friendlyError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _confirmSwitch({
    required SignInSecurityMethod from,
    required SignInSecurityMethod to,
  }) {
    final switching = from != SignInSecurityMethod.none;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(switching ? 'Change sign-in security?' : 'Turn on security?'),
        content: Text(
          switching
              ? 'You are switching from ${from.settingsLabel} to '
                  '${to.settingsLabel}. You will confirm your password and '
                  'finish setup for the new method before the old one is '
                  'turned off. Cancel anytime to keep ${from.settingsLabel}.'
              : to == SignInSecurityMethod.none
                  ? 'Turn off the extra sign-in step? You will sign in with '
                      'email and password only.'
                  : 'Turn on ${to.settingsLabel}? You will confirm your '
                      'password and complete setup before it protects sign-in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(switching ? 'Continue' : 'Continue'),
          ),
        ],
      ),
    );
  }

  Future<String?> _askPassword({required String helper}) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm password'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.text,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: 'Current password',
            border: const OutlineInputBorder(),
            helperText: helper,
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty) return null;
    return result;
  }

  Future<String?> _askOtpCode({
    required String title,
    required String helper,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          autofillHints: const [AutofillHints.oneTimeCode],
          decoration: InputDecoration(
            labelText: '6-digit code',
            border: const OutlineInputBorder(),
            helperText: helper,
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.trim().length < 6) return null;
    return result.trim();
  }

  Future<void> _disableAll() async {
    final password = await _askPassword(
      helper: 'Required to turn off extra sign-in security.',
    );
    if (password == null) throw _Cancelled();
    await _security.disableExtraSecurity(
      session: session,
      password: password,
    );
  }

  Future<void> _enableEmailOtp({required SignInSecurityMethod from}) async {
    final password = await _askPassword(
      helper: 'Required before we email a confirmation code.',
    );
    if (password == null) throw _Cancelled();
    await _security.reauthenticate(password);

    // Why: sendLoginOtp requires the pref on; set temporarily then confirm.
    final previousMethod = from;
    session.setEmailLoginOtpEnabled(true);
    try {
      await _auth.persistEmailLoginOtpPref(session);
      final debugCode = await _auth.sendLoginOtp(session);
      if (!mounted) throw _Cancelled();
      final code = await _askOtpCode(
        title: 'Confirm email code',
        helper: debugCode != null && debugCode.isNotEmpty
            ? 'Enter the 6-digit code we emailed (debug: $debugCode).'
            : 'Enter the 6-digit code we just emailed to prove you can '
                'receive sign-in codes.',
      );
      if (code == null) {
        session.setSignInSecurityMethod(previousMethod);
        await _security.persistMethod(session, previousMethod);
        throw _Cancelled();
      }
      final ok = await _auth.verifyLoginOtp(session: session, code: code);
      if (!ok) {
        session.setSignInSecurityMethod(previousMethod);
        await _security.persistMethod(session, previousMethod);
        throw StateError('email_otp_confirm_failed');
      }
      await _security.finalizeEmailOtpAfterVerifiedCode(
        session: session,
        password: password,
      );
    } catch (e) {
      if (e is! _Cancelled) {
        session.setSignInSecurityMethod(previousMethod);
        try {
          await _security.persistMethod(session, previousMethod);
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<void> _enableAuthenticator({
    required SignInSecurityMethod from,
  }) async {
    final password = await _askPassword(
      helper: 'Required to start authenticator enrollment.',
    );
    if (password == null) throw _Cancelled();

    if (!mounted) throw _Cancelled();
    final nicknameController = TextEditingController(text: 'Authenticator');
    final nickname = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Name this authenticator'),
        content: TextField(
          controller: nicknameController,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'e.g. iPhone Authenticator',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, nicknameController.text.trim()),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    nicknameController.dispose();
    if (nickname == null || nickname.length < 2) throw _Cancelled();

    final draft = await _security.beginAuthenticatorEnrollment(
      password: password,
    );
    if (!mounted) throw _Cancelled();

    final code = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _TotpSetupDialog(draft: draft),
    );
    if (code == null || code.trim().length < 6) throw _Cancelled();

    await _security.confirmAuthenticatorEnrollment(
      session: session,
      draft: draft,
      oneTimePassword: code,
      displayName: nickname,
    );
  }

  void _snack(String message) {
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _friendlyError(Object e) {
    if (e is _Cancelled) return 'Cancelled — previous security kept.';
    final raw = '$e';
    if (raw.contains('wrong-password') ||
        raw.contains('INVALID_LOGIN_CREDENTIALS') ||
        raw.contains('invalid-credential')) {
      return 'That password was incorrect. Previous security kept.';
    }
    if (raw.contains('email_otp_confirm_failed')) {
      return 'That email code was wrong or expired. Previous security kept.';
    }
    if (raw.contains('invalid-verification-code')) {
      return 'That authenticator code was wrong. Previous security kept.';
    }
    return AdminMfaService.describeEnrollmentFailure(e);
  }

  @override
  Widget build(BuildContext context) {
    final active = _active;
    final verified = session.profile.emailVerified;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Choose one extra step after your password. You can change it '
          'later — we will ask you to confirm before switching.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        for (final method in SignInSecurityMethod.values) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: widget.dense,
            leading: Icon(
              active == method
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: active == method
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outline,
            ),
            title: Text(method.settingsLabel),
            subtitle: Text(
              !verified && method.requiresVerifiedEmail
                  ? 'Verify your email first to turn this on'
                  : method.settingsSubtitle,
            ),
            enabled: !_busy &&
                (verified || !method.requiresVerifiedEmail),
            onTap: _busy || (!verified && method.requiresVerifiedEmail)
                ? null
                : () => _select(method),
          ),
        ],
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
      ],
    );
  }
}

class _Cancelled implements Exception {}

class _TotpSetupDialog extends StatefulWidget {
  const _TotpSetupDialog({required this.draft});

  final AdminTotpEnrollmentDraft draft;

  @override
  State<_TotpSetupDialog> createState() => _TotpSetupDialogState();
}

class _TotpSetupDialogState extends State<_TotpSetupDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Set up authenticator'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Scan this QR code in your authenticator app, then enter '
              'the 6-digit code to confirm.',
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 180,
              height: 180,
              child: QrImageView(
                data: widget.draft.qrCodeUrl,
                version: QrVersions.auto,
                size: 180,
              ),
            ),
            const SizedBox(height: 8),
            SelectableText(
              widget.draft.secret.secretKey,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              autofillHints: const [AutofillHints.oneTimeCode],
              decoration: const InputDecoration(
                labelText: 'Authenticator code',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (v) => Navigator.pop(context, v.trim()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}
