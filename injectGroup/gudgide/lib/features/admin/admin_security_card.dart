import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/admin_security_policy.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/staff_settings_screen.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/admin_security_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Dashboard security nag — hidden once authenticator MFA is enrolled.
class AdminSecurityDashboardCard extends StatefulWidget {
  const AdminSecurityDashboardCard({
    super.key,
    required this.session,
    this.onSecurityChanged,
  });

  final SessionState session;

  /// Fired after a security reload (e.g. MFA enrolled) so the access gate can clear.
  final VoidCallback? onSecurityChanged;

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

  Future<void> _load({bool notifyParent = false}) async {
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
    if (notifyParent) {
      widget.onSecurityChanged?.call();
    }
  }

  bool _fallbackProtected = false;

  /// Authenticator MFA alone satisfies the Dashboard auth nag; passkey is optional.
  bool get _authComplete =>
      (_state?.mfaFactorCount ?? 0) > 0 || _fallbackProtected;

  @override
  Widget build(BuildContext context) {
    // Why: hide as soon as Auth MFA is enrolled — do not wait for a passkey.
    if (_loading || _authComplete) {
      return const SizedBox.shrink();
    }

    final isSuper = widget.session.roles.contains('superAdmin');
    final deviceCount = _state?.devices.length ?? 0;
    final maxDevices = _state?.maxDevices ??
        AdminSecurityPolicy.maxActiveDevices(isSuperAdmin: isSuper);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppSectionCard(
        title: 'Sign-in security',
        // Why: cream nag panel keeps a light fill in dark mode — re-pair text.
        child: GudGideTheme.forceLightSurface(
          context: context,
          child: Builder(
            builder: (context) {
              final scheme = Theme.of(context).colorScheme;
              return Container(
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
                            color: scheme.errorContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.shield_outlined,
                            color: scheme.error,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Action required',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Enroll an authenticator before working queues. '
                                'A passkey is optional. '
                                '${AdminSecurityPolicy.limitLabel(isSuperAdmin: isSuper)}.',
                                style: GudGideChromeText.description(context),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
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
                          label: 'No authenticator',
                          ok: false,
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
                            await _load(notifyParent: true);
                          },
                          child: const Text('Protect this account'),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => _load(notifyParent: true),
                          child: const Text('Refresh'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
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
