import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/admin_passkey_web.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Staff Settings → Security: enroll passkey preference + TOTP, list factors.
class StaffSecuritySection extends StatefulWidget {
  const StaffSecuritySection({super.key});

  @override
  State<StaffSecuritySection> createState() => _StaffSecuritySectionState();
}

class _StaffSecuritySectionState extends State<StaffSecuritySection> {
  final _mfa = AdminMfaService();
  List<MultiFactorInfo> _factors = const [];
  bool _loading = true;
  bool _busy = false;
  String? _statusError;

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
      final factors = await _mfa.enrolledFactors();
      if (!mounted) return;
      setState(() {
        _factors = factors;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _statusError = 'Could not load security factors.';
      });
    }
  }

  Future<void> _enrollTotp() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final draft = await _mfa.beginTotpEnrollment();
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
        setState(() => _busy = false);
        return;
      }
      await _mfa.confirmTotpEnrollment(
        draft: draft,
        oneTimePassword: code,
      );
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Authenticator enrolled.')),
      );
      await _reload();
    } catch (e) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AdminMfaService.describeEnrollmentFailure(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enrollPasskey() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // Why: Auth MFA is TOTP; passkey UX prefers platform manager + WebAuthn id.
      if (_factors.isEmpty) {
        await _enrollTotp();
        if (_factors.isEmpty && mounted) {
          // Enroll dialog cancelled — still try passkey preference if TOTP exists.
        }
      }
      final user = FirebaseAuth.instance.currentUser;
      final display = user?.displayName?.trim().isNotEmpty == true
          ? user!.displayName!.trim()
          : (user?.email ?? 'Staff');
      final ok = await _mfa.enrollPlatformPasskeyPreference(
        userDisplayName: display,
      );
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Passkey preference saved for this device.'
                : AdminPasskeyWeb.instance.isSupported
                    ? 'Passkey not completed — use authenticator enrollment.'
                    : 'Passkeys need a supported browser; enroll authenticator instead.',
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

  Future<void> _remove(MultiFactorInfo info) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove factor?'),
        content: Text(
          'Remove “${info.displayName ?? info.factorId}”? Keep at least one '
          'factor enrolled to use Admin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _busy = true);
    try {
      await _mfa.unenrollFactor(info);
      if (!mounted) return;
      await _reload();
    } catch (e) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final protected = _factors.isNotEmpty;
    return AppSectionCard(
      title: 'Security',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Staff and super admins must use sign-in 2FA. Prefer a passkey / '
            'password manager when available; authenticator (TOTP) is required '
            'as the Auth second factor.',
            style: GudGideChromeText.description(context),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                label: Text(protected ? 'Protected' : 'Action required'),
                backgroundColor: protected
                    ? Theme.of(context).colorScheme.primaryContainer
                    : Theme.of(context).colorScheme.errorContainer,
              ),
              if (_loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (_statusError != null) ...[
            const SizedBox(height: 8),
            Text(
              _statusError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 12),
          for (final f in _factors)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(f.displayName ?? f.factorId),
              subtitle: Text(f is TotpMultiFactorInfo ? 'Authenticator' : f.factorId),
              trailing: IconButton(
                tooltip: 'Remove',
                onPressed: _busy ? null : () => _remove(f),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonal(
                onPressed: _busy ? null : _enrollPasskey,
                child: const Text('Add passkey'),
              ),
              FilledButton(
                onPressed: _busy ? null : _enrollTotp,
                child: const Text('Add authenticator'),
              ),
            ],
          ),
        ],
      ),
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
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                try {
                  await widget.onOpenPasskeyManager();
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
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
