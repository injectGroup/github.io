import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/iap_products.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';
import 'package:gudgide/services/ai_usage_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/iap_service.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:url_launcher/url_launcher.dart';

/// Plan comparison. On iOS, Plus is an App Store auto-renewable subscription.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, required this.session});

  final SessionState session;

  static Future<void> open(BuildContext context, SessionState session) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlanScreen(session: session),
      ),
    );
  }

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late final Stream<Map<String, dynamic>?> _usage =
      AiUsageService().watchUsage();
  final IapService _iap = IapService();
  final AuthService _auth = AuthService();

  bool _busy = false;
  String? _statusLine;

  SessionState get session => widget.session;

  bool get _iosStore =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    if (_iosStore) {
      _iap.init(onPurchaseUpdate: _onPurchaseUpdate);
    }
  }

  @override
  void dispose() {
    _iap.dispose();
    super.dispose();
  }

  Future<void> _onPurchaseUpdate(PurchaseDetails details) async {
    if (details.status == PurchaseStatus.pending) {
      if (!mounted) return;
      setState(() {
        _busy = true;
        _statusLine = 'Waiting for the App Store…';
      });
      return;
    }
    if (details.status == PurchaseStatus.error) {
      await _iap.completePurchase(details);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusLine = details.error?.message ?? 'Purchase failed.';
      });
      return;
    }
    if (details.status == PurchaseStatus.canceled) {
      await _iap.completePurchase(details);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusLine = null;
      });
      return;
    }
    if (details.status == PurchaseStatus.purchased ||
        details.status == PurchaseStatus.restored) {
      if (details.productID != IapProducts.plusMonthly) {
        await _iap.completePurchase(details);
        return;
      }
      final confirmed = await _iap.confirmWithServer(details);
      await _iap.completePurchase(details);
      await _auth.loadProfileInto(session);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusLine = confirmed.ok
            ? (confirmed.message ?? 'Plus is active.')
            : (confirmed.message ?? 'Could not activate Plus.');
      });
      if (confirmed.ok && mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('gudgide Plus is active on your account.')),
        );
      }
    }
  }

  /// Why: the start-now / 14-day cooling-off ack belongs in the payment step
  /// after Upgrade — not as a gate on the Plan list before the member decides.
  Future<void> _openUpgradeConfirm() async {
    if (!_iosStore || _busy) return;
    final priceLabel = _iap.plusPriceLabel ??
        (session.paymentRegion == 'UK' ? '£7.99/mo' : 'price via App Store');
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      builder: (ctx) => _PlusUpgradeConfirmSheet(priceLabel: priceLabel),
    );
    if (confirmed != true || !mounted) return;
    await _buyPlus();
  }

  Future<void> _buyPlus() async {
    if (!_iosStore) return;
    setState(() {
      _busy = true;
      _statusLine = 'Opening the App Store…';
    });
    final started = await _iap.buyPlusMonthly();
    if (!started && mounted) {
      setState(() {
        _busy = false;
        _statusLine = _iap.lastError ??
            'Could not start the purchase. Try Restore purchases.';
      });
    }
  }

  Future<void> _restore() async {
    if (!_iosStore) return;
    setState(() {
      _busy = true;
      _statusLine = 'Restoring purchases…';
    });
    try {
      await _iap.restorePurchases();
      await _auth.loadProfileInto(session);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusLine = isPlusMember(session.profile)
            ? 'Plus restored on this account.'
            : 'No active Plus subscription found for this Apple ID.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusLine = 'Restore failed. Try again later.';
      });
    }
  }

  Future<void> _openManageSubscriptions() async {
    final uri = Uri.parse('https://apps.apple.com/account/subscriptions');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final gateway = PaymentsService.gatewayForRegion(session.paymentRegion);
        final isPlus = isPlusMember(session.profile);
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        final animDuration =
            reduceMotion ? Duration.zero : const Duration(milliseconds: 220);
        final storePrice = _iap.plusPriceLabel;
        final priceLine = storePrice ??
            (session.paymentRegion == 'UK' ? '£7.99/mo' : 'price via App Store');

        return Scaffold(
          appBar: AppBar(
            title: const Text('Plan'),
            actions: [
              IconButton(
                onPressed: () => showMenuFeedback(context, session, 'Plan'),
                icon: const AppIcon(GudgideIcon.feedback),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              AppSectionIntro(
                title: 'Plan',
                storageKey: 'plan_intro',
                child: Text(
                  _iosStore
                      ? 'Free covers Stage 1 and starter AI. Plus unlocks the '
                          'full Journey and monthly AI via an App Store '
                          'subscription you can cancel any time.'
                      : 'Plus is purchased in the iOS app via the App Store. '
                          'Billing guidance: ${PaymentsService.label(gateway)}.',
                ),
              ),
              AppSectionCard(
                title: 'Your plan',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Free'),
                      subtitle: Text(
                        'Stage 1, Discover, Lounge, and '
                        '${AiAllowance.starterCredits} starter AI credits.',
                      ),
                      isThreeLine: true,
                      trailing: _PlanActionSwap(
                        duration: animDuration,
                        child: isPlus
                            ? const SizedBox.shrink(
                                key: ValueKey('free-hidden'),
                              )
                            : _goldCurrentButton(
                                key: const ValueKey('free-current'),
                              ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('gudgide Plus'),
                      subtitle: Text(
                        'Stages 2–7, Journey chat, '
                        '${AiAllowance.plusMonthlyMessages} AI messages / month, '
                        'document checks, Smart Notes · $priceLine',
                      ),
                      isThreeLine: true,
                      trailing: _PlanActionSwap(
                        duration: animDuration,
                        child: isPlus
                            ? _goldCurrentButton(
                                key: const ValueKey('plus-current'),
                              )
                            : _iosStore
                                // Why: Current keeps brand gold as the selected/
                                // active marker; Upgrade stays tonal so it does
                                // not compete for attention with the active plan.
                                ? FilledButton.tonal(
                                    key: const ValueKey('plus-upgrade'),
                                    onPressed:
                                        _busy ? null : _openUpgradeConfirm,
                                    child: Text(
                                      storePrice == null
                                          ? 'Upgrade'
                                          : 'Upgrade · $storePrice',
                                    ),
                                  )
                                : const OutlinedButton(
                                    key: ValueKey('plus-ios-only'),
                                    onPressed: null,
                                    child: Text('iOS App Store'),
                                  ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_statusLine != null || _busy) ...[
                const SizedBox(height: 8),
                if (_statusLine != null)
                  Text(
                    _statusLine!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                if (_busy) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(),
                ],
              ],
              AppSectionCard(
                title: 'AI usage',
                child: StreamBuilder<Map<String, dynamic>?>(
                  stream: _usage,
                  builder: (context, snap) {
                    final left = AiAllowance.creditsLeft(
                      session.profile.planTier,
                      snap.data,
                      now: DateTime.now(),
                    );
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isPlus
                            ? 'Messages left this month'
                            : 'Starter credits left',
                      ),
                      trailing: Text(
                        '$left',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    );
                  },
                ),
              ),
              // Why: Guideline 3.1.2 — Privacy + Terms must be reachable from
              // the subscription surface before / after purchase.
              AppSectionCard(
                title: 'Subscription',
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Privacy Policy'),
                      trailing: const AppIcon(GudgideIcon.chevronRight),
                      onTap: () => LegalDocumentScreen.open(
                        context,
                        LegalDocKind.privacy,
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Terms of Use'),
                      trailing: const AppIcon(GudgideIcon.chevronRight),
                      onTap: () => LegalDocumentScreen.open(
                        context,
                        LegalDocKind.terms,
                      ),
                    ),
                    if (_iosStore) ...[
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Restore purchases'),
                        subtitle: const Text(
                          'Use if you already bought Plus on this Apple ID',
                        ),
                        trailing: const AppIcon(GudgideIcon.chevronRight),
                        onTap: _busy ? null : _restore,
                      ),
                    ],
                    if (_iosStore && isPlus) ...[
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Manage subscription'),
                        subtitle: const Text('Opens Apple subscription settings'),
                        trailing: const AppIcon(GudgideIcon.chevronRight),
                        onTap: _openManageSubscriptions,
                      ),
                    ],
                  ],
                ),
              ),
              if (FeatureFlags.advisors)
                AppSectionCard(
                  title: 'Advisor session',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Book a paid human advisor checkpoint. Separate from Plus.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonal(
                        onPressed: () async {
                          final intent = PaymentsService.createCheckoutIntent(
                            region: session.paymentRegion,
                            product: 'advisor_session',
                            amountMinor: session.paymentRegion == 'UK'
                                ? 9900
                                : 7500000,
                          );
                          await PaymentsService().reportCheckoutEvent(
                            intent: intent,
                            email: session.profile.email,
                            status: 'recorded',
                          );
                          if (!context.mounted) return;
                          TopNoticeMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Advisor intent ready · ${intent['currency']} '
                                '${intent['amountMinor']}. Team notified at '
                                'team@gudgide.com.',
                              ),
                            ),
                          );
                        },
                        child: const Text('Book advisor'),
                      ),
                    ],
                  ),
                ),
              AppSectionCard(
                title: 'Billing',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    session.corridor.name == 'uk'
                        ? 'United Kingdom'
                        : 'Nigeria',
                  ),
                  subtitle: Text(
                    _iosStore
                        ? 'Charged through the App Store'
                        : PaymentsService.label(gateway),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static Widget _goldCurrentButton({required Key key}) {
    return Builder(
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        return FilledButton(
          key: key,
          style: FilledButton.styleFrom(
            disabledBackgroundColor: scheme.primary,
            disabledForegroundColor: scheme.onPrimary,
          ),
          onPressed: null,
          child: const Text('Current'),
        );
      },
    );
  }
}

class _PlanActionSwap extends StatelessWidget {
  const _PlanActionSwap({required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Payment-step ack before the App Store sheet.
///
/// Why: UK CCR 2013 needs an express start-now request plus acknowledgement
/// that the 14-day refund is reduced by days used — capture that here, not on
/// the Plan list before the member taps Upgrade.
class _PlusUpgradeConfirmSheet extends StatefulWidget {
  const _PlusUpgradeConfirmSheet({required this.priceLabel});

  final String priceLabel;

  @override
  State<_PlusUpgradeConfirmSheet> createState() =>
      _PlusUpgradeConfirmSheetState();
}

class _PlusUpgradeConfirmSheetState extends State<_PlusUpgradeConfirmSheet> {
  bool _startNowAck = false;

  void _toggleAck() => setState(() => _startNowAck = !_startNowAck);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Material(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AppSheetHeader(
                title: 'Upgrade to Plus',
                subtitle: 'Review, then continue to Apple',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.55,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'gudgide Plus',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.priceLabel,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Auto-renews monthly through the App Store. '
                              'Cancel any time in Settings → Apple ID → '
                              'Subscriptions.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Material(
                      color: _startNowAck
                          ? scheme.primaryContainer.withValues(alpha: 0.45)
                          : scheme.surfaceContainerHighest.withValues(
                              alpha: 0.35,
                            ),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: _toggleAck,
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Checkbox(
                                value: _startNowAck,
                                onChanged: (_) => _toggleAck(),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Text(
                                    'Start Plus now. If I cancel within 14 days, '
                                    'any refund is reduced by days already used '
                                    '(App Store refunds follow Apple’s policy).',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _startNowAck
                          ? () => Navigator.of(context).pop(true)
                          : null,
                      child: const Text('Continue to App Store'),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Not now'),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => LegalDocumentScreen.open(
                            context,
                            LegalDocKind.privacy,
                          ),
                          child: const Text('Privacy'),
                        ),
                        TextButton(
                          onPressed: () => LegalDocumentScreen.open(
                            context,
                            LegalDocKind.terms,
                          ),
                          child: const Text('Terms'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
