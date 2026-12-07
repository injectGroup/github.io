import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/admin_security_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/admin_passkey_web.dart';
import 'package:gudgide/services/admin_security_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/mfa_backup_codes_dialog.dart';
import 'package:gudgide/widgets/sign_in_security_method_section.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Staff Settings → Security: beautiful enroll + activations + devices.
class StaffSecuritySection extends StatefulWidget {
  const StaffSecuritySection({
    super.key,
    required this.session,
  });

  final SessionState session;

  @override
  State<StaffSecuritySection> createState() => _StaffSecuritySectionState();
}

class _StaffSecuritySectionState extends State<StaffSecuritySection> {
  final _mfa = AdminMfaService();
  final _security = AdminSecurityService();
  AdminSecurityState? _state;
  bool _loading = true;
  bool _busy = false;
  String? _statusError;
  String? _localDeviceId;

  bool get _isSuper => widget.session.roles.contains('superAdmin');

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _statusError = null;
    });
    try {
      final id = await _security.localDeviceId();
      final state = await _security.loadState();
      if (!mounted) return;
      setState(() {
        _localDeviceId = id;
        _state = state;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _statusError = 'Could not load security state.';
      });
    }
  }

  Future<String?> _askNickname({
    required String title,
    String hint = 'e.g. MacBook · Chrome',
    String? initial,
  }) async {
    final controller = TextEditingController(text: initial ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: hint,
            border: const OutlineInputBorder(),
            helperText: 'At least 2 characters — shown on activations.',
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
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.trim().length < 2) return null;
    return result.trim();
  }

  Future<String?> _askPassword() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm password'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          // Why: plain text keyboard so symbols stay reachable on phones.
          keyboardType: TextInputType.text,
          autofillHints: const [AutofillHints.password],
          decoration: const InputDecoration(
            labelText: 'Current password',
            border: OutlineInputBorder(),
            helperText: 'Required to start authenticator enrollment.',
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

  Future<void> _enrollTotp({bool nested = false}) async {
    if (_busy && !nested) return;
    final nickname = await _askNickname(
      title: 'Name this authenticator',
      hint: 'e.g. iPhone Authenticator',
    );
    if (nickname == null) return;
    final password = await _askPassword();
    if (password == null) return;
    if (!nested) setState(() => _busy = true);
    try {
      final draft = await _mfa.beginTotpEnrollment(password: password);
      if (!mounted) return;
      final code = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => _TotpEnrollDialog(
          draft: draft,
          onOpenPasskeyManager: () => _mfa.preferPasskeyManager(draft),
        ),
      );
      if (code == null || code.isEmpty) {
        if (!nested && mounted) setState(() => _busy = false);
        return;
      }
      await _mfa.confirmTotpEnrollment(
        draft: draft,
        oneTimePassword: code,
        displayName: nickname,
      );
      final factors = await _mfa.enrolledFactors();
      final latest = factors.cast<MultiFactorInfo?>().firstWhere(
            (f) => f is TotpMultiFactorInfo,
            orElse: () => factors.isEmpty ? null : factors.last,
          );
      if (latest != null) {
        await _security.renameFactor(
          factorKey: latest.uid,
          nickname: nickname,
          kind: 'totp',
          deviceLabel: nickname,
        );
      }
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('“$nickname” enrolled.')),
      );
      await _issueAndShowBackupCodes();
      await _reload();
    } catch (e) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AdminMfaService.describeEnrollmentFailure(e))),
        );
      }
      // Why: passkey flow must stop if TOTP enrollment failed.
      if (nested) rethrow;
    } finally {
      if (!nested && mounted) setState(() => _busy = false);
    }
  }

  Future<void> _issueAndShowBackupCodes() async {
    try {
      final issue = await _mfa.issueBackupCodes();
      if (!mounted || issue.codes.isEmpty) return;
      await showMfaBackupCodesDialog(context: context, issue: issue);
    } catch (e) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Authenticator enrolled, but backup codes failed: $e. '
            'Use Generate backup codes below.',
          ),
        ),
      );
    }
  }

  Future<void> _generateBackupCodes() async {
    if (_busy) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          (_state?.hasBackupCodes ?? false)
              ? 'Regenerate backup codes?'
              : 'Generate backup codes?',
        ),
        content: Text(
          (_state?.hasBackupCodes ?? false)
              ? 'Unused old codes will stop working. We’ll show new codes once '
                  'and email them when mail is available.'
              : 'We’ll create one-time codes you can use if you lose your '
                  'authenticator, show them once, and email a copy when possible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _busy = true);
    try {
      await _issueAndShowBackupCodes();
      await _reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enrollPasskey() async {
    if (_busy) return;
    final nickname = await _askNickname(
      title: 'Name this passkey',
      hint: 'e.g. This Mac · Touch ID',
    );
    if (nickname == null) return;
    setState(() => _busy = true);
    try {
      if ((_state?.mfaFactorCount ?? 0) == 0) {
        // Why: passkey preference still needs Auth TOTP first; nested skips the
        // outer busy guard so enrollment is not a no-op.
        await _enrollTotp(nested: true);
      }
      final user = FirebaseAuth.instance.currentUser;
      final display = user?.displayName?.trim().isNotEmpty == true
          ? user!.displayName!.trim()
          : (user?.email ?? 'Staff');
      final ok = await _mfa.enrollPlatformPasskeyPreference(
        userDisplayName: display,
        nickname: nickname,
        deviceLabel: nickname,
      );
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Passkey “$nickname” saved for this device.'
                : AdminPasskeyWeb.instance.isSupported
                    ? 'Passkey not completed — authenticator still protects you.'
                    : 'Passkeys need a supported browser; authenticator is enough.',
          ),
        ),
      );
      await _reload();
    } catch (e) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Passkey setup failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _registerThisDevice() async {
    final nickname = await _askNickname(
      title: 'Name this device',
      hint: 'e.g. Office laptop',
    );
    if (nickname == null) return;
    setState(() => _busy = true);
    try {
      final result = await _security.touchSession(nickname: nickname);
      if (!mounted) return;
      if (result.needsApproval) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message ??
                  'Waiting for approval from a trusted device.',
            ),
          ),
        );
      } else if (result.ok) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.replacedOthers
                  ? 'This is now your only Super admin device.'
                  : 'Device “$nickname” is trusted for Admin.',
            ),
          ),
        );
      }
      await _reload();
    } catch (e) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final protected = state?.isProtected ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionCard(
          title: 'Security',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HeroBanner(
                protected: protected,
                loading: _loading,
                policyLabel: state?.policyLabel ??
                    AdminSecurityPolicy.limitLabel(isSuperAdmin: _isSuper),
                blurb: AdminSecurityPolicy.limitBlurb(isSuperAdmin: _isSuper),
              ),
              if (_statusError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 14),
              SignInSecurityMethodSection(
                session: widget.session,
                dense: true,
                onChanged: _reload,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _enrollPasskey,
                    icon: const Icon(Icons.key_outlined, size: 18),
                    label: const Text('Add passkey'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _enrollTotp,
                    icon: const Icon(Icons.phonelink_lock_outlined, size: 18),
                    label: const Text('Add authenticator'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _registerThisDevice,
                    icon: const Icon(Icons.devices_outlined, size: 18),
                    label: const Text('Trust this device'),
                  ),
                  if ((state?.mfaFactorCount ?? 0) > 0)
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _generateBackupCodes,
                      icon: const Icon(Icons.vpn_key_outlined, size: 18),
                      label: Text(
                        (state?.hasBackupCodes ?? false)
                            ? 'Regenerate backup codes'
                            : 'Generate backup codes',
                      ),
                    ),
                ],
              ),
              if (state != null && state.mfaFactorCount > 0) ...[
                const SizedBox(height: 12),
                Text(
                  state.hasBackupCodes
                      ? 'Backup codes remaining: ${state.backupCodesRemaining} '
                          'of ${state.backupCodesTotal}. Use one on Verify it’s '
                          'you if you lose your authenticator.'
                      : 'No backup codes yet — generate them so you are not '
                          'locked out without your authenticator.',
                  style: GudGideChromeText.description(context),
                ),
              ],
            ],
          ),
        ),
        if (state != null) ...[
          AppSectionCard(
            title: 'Activations',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Named factors that protect sign-in. Rename anytime.',
                  style: GudGideChromeText.description(context),
                ),
                const SizedBox(height: 10),
                if (state.passkeys.isEmpty && state.factors.isEmpty)
                  const _EmptyHint(
                    text: 'No activations yet — add a passkey or authenticator.',
                  ),
                for (final p in state.passkeys)
                  _ActivationTile(
                    icon: Icons.key_outlined,
                    title: p.nickname,
                    subtitle: [
                      'Passkey · ${p.platform}',
                      if (p.deviceLabel != null) p.deviceLabel!,
                      if (p.enrolledAt != null) 'Added ${_shortDate(p.enrolledAt!)}',
                    ].join(' · '),
                    onRename: () async {
                      final next = await _askNickname(
                        title: 'Rename passkey',
                        initial: p.nickname,
                      );
                      if (next == null) return;
                      await _security.renameFactor(
                        factorKey: 'passkey:${p.credentialId}',
                        nickname: next,
                        kind: 'passkey',
                        deviceLabel: p.deviceLabel,
                      );
                      await _reload();
                    },
                  ),
                for (final f in state.factors)
                  _ActivationTile(
                    icon: Icons.phonelink_lock_outlined,
                    title: f.label,
                    subtitle: [
                      f.kind == 'totp' ? 'Authenticator (TOTP)' : f.kind,
                      if (f.deviceLabel != null) f.deviceLabel!,
                      if (f.enrolledAt != null) 'Added ${_shortDate(f.enrolledAt!)}',
                    ].join(' · '),
                    onRename: () async {
                      final next = await _askNickname(
                        title: 'Rename authenticator',
                        initial: f.label,
                      );
                      if (next == null) return;
                      await _security.renameFactor(
                        factorKey: f.uid,
                        nickname: next,
                        kind: f.kind,
                        deviceLabel: f.deviceLabel,
                      );
                      await _reload();
                    },
                  ),
              ],
            ),
          ),
          AppSectionCard(
            title: 'Logged-in devices',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${state.devices.length} of ${state.maxDevices} slots in use. '
                  '${AdminSecurityPolicy.limitBlurb(isSuperAdmin: state.isSuperAdmin)}',
                  style: GudGideChromeText.description(context),
                ),
                const SizedBox(height: 10),
                if (state.devices.isEmpty)
                  const _EmptyHint(
                    text: 'No trusted devices yet — tap Trust this device.',
                  ),
                for (final d in state.devices)
                  _DeviceTile(
                    device: d,
                    isThisDevice: d.id == _localDeviceId,
                    onRename: () async {
                      final next = await _askNickname(
                        title: 'Rename device',
                        initial: d.nickname,
                      );
                      if (next == null) return;
                      await _security.renameDevice(
                        deviceId: d.id,
                        nickname: next,
                      );
                      await _reload();
                    },
                    onRevoke: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Revoke device?'),
                          content: Text(
                            '“${d.nickname}” will lose Admin access until trusted again.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Revoke'),
                            ),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      await _security.revokeDevice(d.id);
                      await _reload();
                    },
                  ),
                if (state.pendingApprovals.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Pending approvals',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  for (final a in state.pendingApprovals)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(a.nickname ?? 'New device'),
                      subtitle: Text(
                        '${a.platform ?? 'device'} · waiting for approval',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () async {
                              await _security.resolveApproval(
                                approvalId: a.id,
                                approve: false,
                              );
                              await _reload();
                            },
                            child: const Text('Deny'),
                          ),
                          FilledButton(
                            onPressed: () async {
                              await _security.resolveApproval(
                                approvalId: a.id,
                                approve: true,
                              );
                              await _reload();
                            },
                            child: const Text('Approve'),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _shortDate(String iso) {
    try {
      final d = DateTime.parse(iso).toLocal();
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) {
      return iso;
    }
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.protected,
    required this.loading,
    required this.policyLabel,
    required this.blurb,
  });

  final bool protected;
  final bool loading;
  final String policyLabel;
  final String blurb;

  @override
  Widget build(BuildContext context) {
    // Why: cream banner stays light in dark mode — force light text tokens.
    return GudGideTheme.forceLightSurface(
      context: context,
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  GudGideColors.accentCream,
                  scheme.surfaceContainerLow,
                ],
              ),
              border: Border.all(
                color: GudGideColors.goldBright.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      protected ? Icons.verified_user : Icons.shield_outlined,
                      color: protected ? GudGideColors.primary : scheme.error,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      protected ? 'Protected' : 'Action required',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const Spacer(),
                    if (loading)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(policyLabel, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(blurb, style: GudGideChromeText.description(context)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ActivationTile extends StatelessWidget {
  const _ActivationTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onRename,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: GudGideColors.primary.withValues(alpha: 0.1),
        child: Icon(icon, color: GudGideColors.primary, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: IconButton(
        tooltip: 'Rename',
        onPressed: onRename,
        icon: const Icon(Icons.edit_outlined, size: 20),
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.device,
    required this.isThisDevice,
    required this.onRename,
    required this.onRevoke,
  });

  final AdminDeviceRow device;
  final bool isThisDevice;
  final VoidCallback onRename;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: GudGideColors.goldBright.withValues(alpha: 0.15),
        child: Icon(
          Icons.laptop_mac_outlined,
          color: GudGideColors.primary,
          size: 20,
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              device.nickname,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (isThisDevice) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: GudGideColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text('This device', style: TextStyle(fontSize: 11)),
            ),
          ],
        ],
      ),
      subtitle: Text(
        [
          device.platform,
          if (device.lastSeenAt != null) 'Seen ${_fmt(device.lastSeenAt!)}',
        ].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Rename',
            onPressed: onRename,
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
          IconButton(
            tooltip: 'Revoke',
            onPressed: onRevoke,
            icon: const Icon(Icons.logout, size: 20),
          ),
        ],
      ),
    );
  }

  String _fmt(String iso) {
    try {
      final d = DateTime.parse(iso).toLocal();
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) {
      return iso;
    }
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text, style: GudGideChromeText.description(context)),
    );
  }
}

class _TotpEnrollDialog extends StatefulWidget {
  const _TotpEnrollDialog({
    required this.draft,
    required this.onOpenPasskeyManager,
  });

  final AdminTotpEnrollmentDraft draft;
  final Future<void> Function() onOpenPasskeyManager;

  @override
  State<_TotpEnrollDialog> createState() => _TotpEnrollDialogState();
}

class _TotpEnrollDialogState extends State<_TotpEnrollDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enroll authenticator'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Scan this QR with your password manager or authenticator, '
              'or open it in the system passkey / OTP app.',
              style: Theme.of(context).textTheme.bodyMedium,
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
            TextButton(
              onPressed: () async {
                try {
                  await widget.onOpenPasskeyManager();
                } catch (_) {
                  if (context.mounted) {
                    TopNoticeMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Could not open password manager.'),
                      ),
                    );
                  }
                }
              },
              child: const Text('Open in password manager'),
            ),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(8),
              ],
              decoration: const InputDecoration(
                labelText: '6-digit code',
                border: OutlineInputBorder(),
              ),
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
          child: const Text('Verify'),
        ),
      ],
    );
  }
}
