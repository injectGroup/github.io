import 'package:flutter/material.dart';
import 'package:gudgide/core/admin_security_policy.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/staff_settings_screen.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/admin_security_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Polished Dashboard security / passkey status card.
class AdminSecurityDashboardCard extends StatefulWidget {
  const AdminSecurityDashboardCard({
    super.key,
    required this.session,
  });

  final SessionState session;

  @override
  State<AdminSecurityDashboardCard> createState() =>
      _AdminSecurityDashboardCardState();
}

class _AdminSecurityDashboardCardState
    extends State<AdminSecurityDashboardCard> {
  final _security = AdminSecurityService();
  final _mfa = AdminMfaService();
  AdminSecurityState? _state;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final state = await _security.loadState();
      if (!mounted) return;
      setState(() {
        _state = state;
        _loading = false;
      });
    } catch (_) {
      // Fallback: Auth factors only.
      final enrolled = await _mfa.hasEnrolledFactors();
      if (!mounted) return;
      setState(() {
        _state = null;
        _loading = false;
        _fallbackProtected = enrolled;
      });
    }
  }

  bool _fallbackProtected = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isSuper = widget.session.roles.contains('superAdmin');
    final protected = _state?.isProtected ?? _fallbackProtected;
    final deviceCount = _state?.devices.length ?? 0;
    final maxDevices = _state?.maxDevices ??
        AdminSecurityPolicy.maxActiveDevices(isSuperAdmin: isSuper);

    return AppSectionCard(
      title: 'Sign-in security',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              GudGideColors.accentCream.withValues(alpha: 0.95),
              scheme.surfaceContainerLow,
              GudGideColors.accentSoft.withValues(alpha: 0.7),
            ],
          ),
          border: Border.all(
            color: GudGideColors.goldBright.withValues(alpha: 0.35),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: protected
                        ? GudGideColors.primary.withValues(alpha: 0.12)
                        : scheme.errorContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    protected ? Icons.verified_user_outlined : Icons.shield_outlined,
                    color: protected ? GudGideColors.primary : scheme.error,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        protected ? 'Protected' : 'Action required',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: GudGideColors.primaryText,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        protected
                            ? 'Passkey preference and authenticator keep Admin locked. '
                                '${AdminSecurityPolicy.limitLabel(isSuperAdmin: isSuper)}.'
                            : 'Enroll a passkey (preferred) and authenticator before '
                                'working queues. Nicknames help you recognise each device.',
                        style: GudGideChromeText.description(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading)
              const LinearProgressIndicator(minHeight: 2)
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatusChip(
                    icon: Icons.key_outlined,
                    label: (_state?.passkeys.isNotEmpty ?? false)
                        ? '${_state!.passkeys.length} passkey'
                        : 'No passkey',
                    ok: _state?.passkeys.isNotEmpty ?? false,
                  ),
                  _StatusChip(
                    icon: Icons.phonelink_lock_outlined,
                    label: (_state?.mfaFactorCount ?? 0) > 0
                        ? '${_state!.mfaFactorCount} authenticator'
                        : 'No authenticator',
                    ok: (_state?.mfaFactorCount ?? 0) > 0 || _fallbackProtected,
                  ),
                  _StatusChip(
                    icon: Icons.devices_outlined,
                    label: '$deviceCount / $maxDevices devices',
                    ok: deviceCount > 0,
                  ),
                ],
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                FilledButton(
                  onPressed: () async {
                    await StaffSettingsScreen.open(
                      context,
                      session: widget.session,
                    );
                    await _load();
                  },
                  child: Text(protected ? 'Manage security' : 'Protect this account'),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _load,
                  child: const Text('Refresh'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.ok,
  });

  final IconData icon;
  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: ok
            ? GudGideColors.primary.withValues(alpha: 0.08)
            : scheme.errorContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: ok
              ? GudGideColors.goldBright.withValues(alpha: 0.4)
              : scheme.error.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: ok ? GudGideColors.primary : scheme.error),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}
