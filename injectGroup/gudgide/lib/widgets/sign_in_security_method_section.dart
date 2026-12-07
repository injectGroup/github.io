import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/sign_in_security_method.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/services/sign_in_security_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/app_tall_sheet.dart';
import 'package:gudgide/widgets/obscuring_text_controller.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Either/or Email OTP ↔ authenticator picker with a full confirmed switch.
///
/// Password-only is not offered. Authenticator enrollment is kept when
/// switching to Email OTP so return is confirm-only when factors remain.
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
  bool _hasAuthenticator = false;
  AuthenticatorProfile _authProfile = const AuthenticatorProfile();
  SignInSecurityPending? _pending;

  SessionState get session => widget.session;

  SignInSecurityMethod get _active => resolveSignInSecurityMethod(
        stored: session.profile.signInSecurityMethod.name,
        emailLoginOtpEnabled: session.profile.emailLoginOtpEnabled,
        hasAuthenticatorFactors: _hasAuthenticator,
      );

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    await _refreshAuthenticatorState();
    await _refreshPendingSwitch();
  }

  Future<void> _refreshAuthenticatorState() async {
    try {
      final enrolled = await _security.hasAuthenticatorEnrolled();
      final profile = await _security.loadAuthenticatorProfile();
      if (!mounted) return;
      setState(() {
        _hasAuthenticator = enrolled;
        _authProfile = profile;
      });
    } catch (e) {
      debugPrint('sign_in_security_refresh_failed: $e');
    }
  }

  Future<void> _refreshPendingSwitch() async {
    try {
      final pending = await _security.loadPendingSwitch();
      if (!mounted) return;
      setState(() => _pending = pending);
    } catch (e) {
      debugPrint('sign_in_security_pending_load_failed: $e');
    }
  }

  Future<void> _select(SignInSecurityMethod next) async {
    if (_busy || !next.isChoosable) return;
    final current = _active;
    if (next == current) return;

    if (!session.profile.emailVerified) {
      _snack('Verify your email first to change sign-in security.');
      return;
    }

    final confirmed = await _confirmSwitch(from: current, to: next);
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      if (next == SignInSecurityMethod.emailOtp) {
        await _enableEmailOtp(from: current);
      } else {
        await _enableAuthenticator(from: current);
      }
      await _refreshAuthenticatorState();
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
    final keepAuth = from == SignInSecurityMethod.authenticator &&
        to == SignInSecurityMethod.emailOtp;
    final body = keepAuth
        ? 'Switch to Email code? Your authenticator stays set up'
            '${_authProfile.hasLabel ? ' (${_authProfile.name})' : ''}'
            ' so you can switch back later by confirming — no new QR '
            'scan if it is still enrolled.'
        : _hasAuthenticator && to == SignInSecurityMethod.authenticator
            ? 'Make authenticator active again? You will confirm your '
                'password'
                '${_authProfile.hasLabel ? ' for ${_authProfile.name}' : ''}'
                ' — no new setup needed.'
            : 'Switch from ${from.settingsLabel} to ${to.settingsLabel}? '
                'You will confirm your password and finish setup for the '
                'new method. Cancel anytime to keep ${from.settingsLabel}.';
    return showAppTallSheet<bool>(
      context: context,
      builder: (ctx) => _SecurityConfirmSheet(
        title: 'Change sign-in security?',
        body: body,
        confirmLabel: 'Continue',
        from: from,
        to: to,
      ),
    );
  }

  Future<String?> _askPassword({required String helper}) async {
    final result = await showAppTallSheet<String>(
      context: context,
      isDismissible: false,
      builder: (ctx) => _PasswordConfirmSheet(helper: helper),
    );
    if (result == null || result.isEmpty) return null;
    return result;
  }

  Future<String?> _askOtpCode({
    required String title,
    required String helper,
  }) async {
    final result = await showAppTallSheet<String>(
      context: context,
      isDismissible: false,
      builder: (ctx) => _OtpCodeSheet(title: title, helper: helper),
    );
    if (result == null || result.trim().length < 6) return null;
    return result.trim();
  }

  Future<({String name, String description})?> _askAuthenticatorLabels({
    String? initialName,
    String? initialDescription,
  }) async {
    // Why: Stateful sheet owns TextEditingControllers so exit animation
    // cannot touch disposed listeners (was crashing name/edit flow).
    return showAppTallSheet<({String name, String description})>(
      context: context,
      builder: (ctx) => _AuthenticatorLabelsSheet(
        initialName: initialName ?? 'Authenticator',
        initialDescription: initialDescription ?? '',
      ),
    );
  }

  Future<void> _editAuthenticatorLabels() async {
    final labels = await _askAuthenticatorLabels(
      initialName: _authProfile.name.isEmpty ? 'Authenticator' : _authProfile.name,
      initialDescription: _authProfile.description,
    );
    if (labels == null) return;
    setState(() => _busy = true);
    try {
      final next = _authProfile.copyWith(
        name: labels.name,
        description: labels.description,
      );
      await _security.saveAuthenticatorProfile(next);
      if (!mounted) return;
      setState(() => _authProfile = next);
      _snack('Authenticator label saved.');
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) _snack('Could not save authenticator label.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Password reauth; if authenticator MFA is enrolled, ask for that code too.
  Future<void> _reauthenticateWithMfa(String password) async {
    try {
      await _security.reauthenticate(password);
    } on AdminMfaChallengeException catch (challenge) {
      if (!mounted) throw _Cancelled();
      final code = await _askOtpCode(
        title: 'Confirm authenticator',
        helper: 'Enter the 6-digit code from your authenticator to confirm '
            'this security change.',
      );
      if (code == null) throw _Cancelled();
      await _security.completeReauthWithAuthenticator(
        challenge: challenge,
        oneTimePassword: code,
      );
    }
  }

  Future<void> _enableEmailOtp({
    required SignInSecurityMethod from,
    bool skipPassword = false,
  }) async {
    // Why: never flip active method until the emailed code verifies — a
    // refresh used to "complete" the switch via early persistEmailLoginOtpPref.
    if (!skipPassword) {
      final password = await _askPassword(
        helper: 'Required before we email a confirmation code.',
      );
      if (password == null) throw _Cancelled();
      await _reauthenticateWithMfa(password);
    }

    await _security.startPendingSwitch(
      from: from,
      to: SignInSecurityMethod.emailOtp,
    );
    if (mounted) {
      setState(() {
        _pending = SignInSecurityPending(
          from: from,
          to: SignInSecurityMethod.emailOtp,
          startedAt: DateTime.now().toUtc(),
        );
      });
    }

    try {
      await _confirmPendingEmailOtp();
    } catch (e) {
      if (e is _Cancelled) {
        await _security.clearPendingSwitch();
        if (mounted) setState(() => _pending = null);
        // Keep previous active method — do not write emailOtp.
        rethrow;
      }
      try {
        await _security.clearPendingSwitch();
      } catch (_) {}
      if (mounted) setState(() => _pending = null);
      rethrow;
    }
  }

  /// Sends + verifies the emailed code while pending; then finalizes method.
  Future<void> _confirmPendingEmailOtp() async {
    final debugCode = await _auth.sendLoginOtp(session);
    if (!mounted) throw _Cancelled();
    final code = await _askOtpCode(
      title: 'Confirm email code',
      helper: debugCode != null && debugCode.isNotEmpty
          ? 'Enter the 6-digit code we emailed (debug: $debugCode).'
          : 'Enter the 6-digit code we just emailed to prove you can '
              'receive sign-in codes.',
    );
    if (code == null) throw _Cancelled();
    final ok = await _auth.verifyLoginOtp(session: session, code: code);
    if (!ok) throw StateError('email_otp_confirm_failed');
    await _security.finalizeEmailOtpAfterVerifiedCode(session: session);
    if (mounted) setState(() => _pending = null);
  }

  Future<void> _finishPendingSwitch() async {
    final pending = _pending;
    if (pending == null || _busy) return;
    setState(() => _busy = true);
    try {
      if (pending.to == SignInSecurityMethod.emailOtp) {
        await _enableEmailOtp(from: pending.from, skipPassword: false);
      } else {
        await _enableAuthenticator(from: pending.from);
      }
      await _refreshAuthenticatorState();
      widget.onChanged?.call();
      if (mounted) {
        _snack('Sign-in security updated to ${pending.to.settingsLabel}.');
      }
    } catch (e) {
      debugPrint('sign_in_security_finish_pending_failed: $e');
      if (!mounted) return;
      if (e is _Cancelled) {
        _snack('Cancelled — previous security kept.');
      } else {
        _snack(_friendlyError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      await _refreshPendingSwitch();
    }
  }

  Future<void> _cancelPendingSwitch() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _security.clearPendingSwitch();
      if (!mounted) return;
      setState(() => _pending = null);
      _snack('Switch cancelled — ${_active.settingsLabel} kept.');
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) _snack('Could not cancel the incomplete switch.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enableAuthenticator({
    required SignInSecurityMethod from,
  }) async {
    final password = await _askPassword(
      helper: _hasAuthenticator
          ? 'Required to make your existing authenticator active again.'
          : 'Required to start authenticator enrollment.',
    );
    if (password == null) throw _Cancelled();

    if (_hasAuthenticator) {
      await _reauthenticateWithMfa(password);
      final enrolled = await _security.hasAuthenticatorEnrolled();
      if (!enrolled) throw StateError('authenticator_not_enrolled');
      await _security.persistMethod(session, SignInSecurityMethod.authenticator);
      return;
    }

    if (!mounted) throw _Cancelled();
    final labels = await _askAuthenticatorLabels(
      initialName: _authProfile.name.isEmpty ? null : _authProfile.name,
      initialDescription: _authProfile.description,
    );
    if (labels == null) throw _Cancelled();

    final draft = await _security.beginAuthenticatorEnrollment(
      password: password,
    );
    if (!mounted) throw _Cancelled();

    final code = await showAppTallSheet<String>(
      context: context,
      isDismissible: false,
      builder: (ctx) => _TotpSetupSheet(draft: draft),
    );
    if (code == null || code.trim().length < 6) throw _Cancelled();

    await _security.confirmAuthenticatorEnrollment(
      session: session,
      draft: draft,
      oneTimePassword: code,
      displayName: labels.name,
      description: labels.description,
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
    if (raw.contains('authenticator_not_enrolled')) {
      return 'No authenticator is enrolled yet. Set one up to continue.';
    }
    if (raw.contains('second-factor-required') ||
        raw.contains('SECOND_FACTOR_REQUIRED')) {
      return 'Confirm with your authenticator code to finish this change.';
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
    final scheme = Theme.of(context).colorScheme;
    // Why: when Email code is active, do not show the saved authenticator
    // name as if it were the current method — keep a quiet enrolled note only.
    final authenticatorIsActive = active == SignInSecurityMethod.authenticator;
    final showNamedAuthenticatorCard =
        authenticatorIsActive && (_hasAuthenticator || _authProfile.hasLabel);
    final showEnrolledQuietNote =
        !authenticatorIsActive && (_hasAuthenticator || _authProfile.hasLabel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          verified
              ? 'Required after your password. Switch anytime — we will ask '
                  'you to confirm before changing.'
              : 'Verify your email before you can choose a method.',
          style: GudGideChromeText.description(context),
        ),
        const SizedBox(height: 12),
        Text('Method', style: GudGideChromeText.sectionTitle(context)),
        const SizedBox(height: 8),
        SegmentedButton<SignInSecurityMethod>(
          segments: [
            for (final method in kChoosableSignInSecurityMethods)
              ButtonSegment<SignInSecurityMethod>(
                value: method,
                label: Text(method.settingsLabel),
                icon: Icon(
                  method == SignInSecurityMethod.emailOtp
                      ? Icons.mark_email_read_outlined
                      : Icons.phonelink_lock_outlined,
                  size: 18,
                ),
              ),
          ],
          selected: {active},
          onSelectionChanged: !verified || _busy
              ? null
              : (next) {
                  if (next.isEmpty) return;
                  _select(next.first);
                },
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.comfortable,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          !verified
              ? 'Verify your email first to turn this on.'
              : active.settingsSubtitle,
          style: GudGideChromeText.description(context),
        ),
        if (_pending != null) ...[
          const SizedBox(height: 16),
          Material(
            color: scheme.tertiaryContainer.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Finish switching to ${_pending!.to.settingsLabel}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'You started this change but did not confirm yet. '
                    '${_active.settingsLabel} stays active until you finish.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onTertiaryContainer,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy ? null : _cancelPendingSwitch,
                          child: const Text('Cancel switch'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _busy ? null : _finishPendingSwitch,
                          child: const Text('Finish'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        if (showEnrolledQuietNote) ...[
          const SizedBox(height: 12),
          Text(
            'Authenticator stays enrolled for switch-back, but Email code '
            'has no device name.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
        if (showNamedAuthenticatorCard) ...[
          const SizedBox(height: 16),
          Text(
            'Your authenticator',
            style: GudGideChromeText.sectionTitle(context),
          ),
          const SizedBox(height: 8),
          Material(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.phonelink_lock_outlined,
                    size: 22,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _authProfile.hasLabel
                              ? _authProfile.name
                              : 'Unnamed authenticator',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _authProfile.description.isNotEmpty
                              ? _authProfile.description
                              : 'Add where the app lives so you can find it later.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit name and description',
                    onPressed: _busy ? null : _editAuthenticatorLabels,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(minHeight: 2),
          ),
      ],
    );
  }
}

class _Cancelled implements Exception {}

/// Shared tall-sheet chrome: AppSheetHeader + scroll body + pinned actions.
class _SecuritySheetScaffold extends StatelessWidget {
  const _SecuritySheetScaffold({
    required this.title,
    this.subtitle,
    required this.body,
    required this.actions,
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSheetHeader(title: title, subtitle: subtitle),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            children: [body],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: actions[i]),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

GudgideIcon _securityMethodIcon(SignInSecurityMethod method) {
  return switch (method) {
    SignInSecurityMethod.emailOtp || SignInSecurityMethod.none =>
      GudgideIcon.email,
    SignInSecurityMethod.authenticator => GudgideIcon.shield,
  };
}

/// Single action glyph above password / OTP / setup sheets.
class _SecurityActionHero extends StatelessWidget {
  const _SecurityActionHero({
    required this.icon,
    required this.label,
    required this.color,
  });

  final GudgideIcon icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(22),
            ),
            alignment: Alignment.center,
            child: AppIcon(
              icon,
              size: 38,
              color: color,
              semanticLabel: label,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

/// Visual from → swap → to for security method confirm sheets.
class _SecuritySwitchHero extends StatelessWidget {
  const _SecuritySwitchHero({
    required this.from,
    required this.to,
  });

  final SignInSecurityMethod from;
  final SignInSecurityMethod to;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    Widget methodBadge(SignInSecurityMethod method, {required bool emphasized}) {
      final fill = emphasized
          ? scheme.primaryContainer
          : scheme.surfaceContainerHighest;
      final ink = emphasized
          ? scheme.onPrimaryContainer
          : scheme.onSurfaceVariant;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.center,
            child: AppIcon(
              _securityMethodIcon(method),
              size: 34,
              color: ink,
              semanticLabel: method.settingsLabel,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            method.settingsLabel,
            textAlign: TextAlign.center,
            style: textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: emphasized ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    }

    return Semantics(
      label: 'Switch from ${from.settingsLabel} to ${to.settingsLabel}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            methodBadge(from, emphasized: false),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 22, 10, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    GudgideIcon.swap,
                    size: 30,
                    color: scheme.primary,
                    semanticLabel: 'Switch',
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Switch',
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            methodBadge(to, emphasized: true),
          ],
        ),
      ),
    );
  }
}

class _SecurityConfirmSheet extends StatelessWidget {
  const _SecurityConfirmSheet({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.from,
    required this.to,
  });

  final String title;
  final String body;
  final String confirmLabel;
  final SignInSecurityMethod from;
  final SignInSecurityMethod to;

  @override
  Widget build(BuildContext context) {
    return _SecuritySheetScaffold(
      title: title,
      subtitle: 'Confirm before you continue',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SecuritySwitchHero(from: from, to: to),
          Text(body, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

class _PasswordConfirmSheet extends StatefulWidget {
  const _PasswordConfirmSheet({required this.helper});

  final String helper;

  @override
  State<_PasswordConfirmSheet> createState() => _PasswordConfirmSheetState();
}

class _PasswordConfirmSheetState extends State<_PasswordConfirmSheet> {
  late final ObscuringTextController _controller = ObscuringTextController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Why: soft-obscure on phones so the symbols pane stays available.
    final soft = preferSoftPasswordObscure();
    _controller.applySoftObscure(soft);
    return _SecuritySheetScaffold(
      title: 'Confirm password',
      subtitle: 'Required to change sign-in security',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SecurityActionHero(
            icon: GudgideIcon.lock,
            label: 'Password',
            color: scheme.primary,
          ),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: !soft,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.text,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              labelText: 'Current password',
              border: const OutlineInputBorder(),
              helperText: widget.helper,
              helperMaxLines: 4,
            ),
            onSubmitted: (v) => Navigator.pop(context, v),
          ),
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}

class _OtpCodeSheet extends StatefulWidget {
  const _OtpCodeSheet({required this.title, required this.helper});

  final String title;
  final String helper;

  @override
  State<_OtpCodeSheet> createState() => _OtpCodeSheetState();
}

class _OtpCodeSheetState extends State<_OtpCodeSheet> {
  late final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isAuthenticator =
        widget.title.toLowerCase().contains('authenticator');
    return _SecuritySheetScaffold(
      title: widget.title,
      subtitle: 'Enter the 6-digit code',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SecurityActionHero(
            icon: isAuthenticator ? GudgideIcon.shield : GudgideIcon.email,
            label: isAuthenticator ? 'Authenticator code' : 'Email code',
            color: scheme.primary,
          ),
          TextField(
            controller: _controller,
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
              helperText: widget.helper,
              helperMaxLines: 4,
            ),
            onSubmitted: (v) => Navigator.pop(context, v.trim()),
          ),
        ],
      ),
      actions: [
        OutlinedButton(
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

class _AuthenticatorLabelsSheet extends StatefulWidget {
  const _AuthenticatorLabelsSheet({
    required this.initialName,
    required this.initialDescription,
  });

  final String initialName;
  final String initialDescription;

  @override
  State<_AuthenticatorLabelsSheet> createState() =>
      _AuthenticatorLabelsSheetState();
}

class _AuthenticatorLabelsSheetState extends State<_AuthenticatorLabelsSheet> {
  late final TextEditingController _nameController =
      TextEditingController(text: widget.initialName);
  late final TextEditingController _descController =
      TextEditingController(text: widget.initialDescription);

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final description = _descController.text.trim();
    if (name.length < 2) return;
    Navigator.pop(context, (name: name, description: description));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _SecuritySheetScaffold(
      title: 'Name this authenticator',
      subtitle: 'So you recognise it later',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SecurityActionHero(
            icon: GudgideIcon.shield,
            label: 'Authenticator',
            color: scheme.primary,
          ),
          TextField(
            controller: _nameController,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Name',
              hintText: 'e.g. iPhone Authenticator',
              border: OutlineInputBorder(),
              helperText: 'A short name you will recognise later.',
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _descController,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Where it is / description',
              hintText: 'e.g. Google Authenticator on work phone',
              border: OutlineInputBorder(),
              helperText: 'App and device so you know where the codes live.',
              helperMaxLines: 3,
            ),
          ),
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Continue'),
        ),
      ],
    );
  }
}

class _TotpSetupSheet extends StatefulWidget {
  const _TotpSetupSheet({required this.draft});

  final AdminTotpEnrollmentDraft draft;

  @override
  State<_TotpSetupSheet> createState() => _TotpSetupSheetState();
}

class _TotpSetupSheetState extends State<_TotpSetupSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _SecuritySheetScaffold(
      title: 'Set up authenticator',
      subtitle: 'Scan the QR code, then confirm',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SecurityActionHero(
            icon: GudgideIcon.shield,
            label: 'Scan & confirm',
            color: scheme.primary,
          ),
          Text(
            'Scan this QR code in your authenticator app, then enter '
            'the 6-digit code to confirm.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 20),
          Center(
            child: SizedBox(
              width: 220,
              height: 220,
              child: QrImageView(
                data: widget.draft.qrCodeUrl,
                version: QrVersions.auto,
                size: 220,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SelectableText(
            widget.draft.secret.secretKey,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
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
      actions: [
        OutlinedButton(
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
