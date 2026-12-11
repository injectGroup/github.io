import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/iap_products.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/plus_plan_benefits.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/user_profile.dart';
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
import 'package:gudgide/widgets/inline_notice.dart';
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
  static const _upgradeSlot = 'plan.upgrade';
  static const _restoreSlot = 'plan.restore';

  late final Stream<Map<String, dynamic>?> _usage =
      AiUsageService().watchUsage();
  final IapService _iap = IapService.instance;
  final AuthService _auth = AuthService();
  final InlineNoticeManager _notices = InlineNoticeManager.instance;

  bool _busy = false;
  Timer? _sheetWatchdog;

  SessionState get session => widget.session;

  bool get _iosStore =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    if (_iosStore) {
      _iap.addPurchaseListener(_onPurchaseUpdate);
      // Why: product price / lastError land after an async StoreKit query —
      // rebuild so Upgrade shows the store price or the failure notice.
      _iap.bootstrap().then((_) async {
        if (!mounted) return;
        if (!_iap.canPurchasePlus) {
          await _iap.refreshProducts();
        }
        if (!mounted) return;
        setState(() {});
        final err = _iap.lastError;
        if (!_iap.canPurchasePlus && err != null && err.isNotEmpty) {
          _notices.error(_upgradeSlot, err);
        }
        // Why: renewals extend planExpiresAt; cancelled+expired must revoke Free.
        if (session.profile.planTier == PlanTier.plus) {
          await _refreshAppleEntitlement();
        }
      });
    }
  }

  @override
  void dispose() {
    _sheetWatchdog?.cancel();
    _notices.clear(_upgradeSlot);
    _notices.clear(_restoreSlot);
    _iap.removePurchaseListener(_onPurchaseUpdate);
    super.dispose();
  }

  Future<void> _onPurchaseUpdate(PurchaseDetails details) async {
    _sheetWatchdog?.cancel();
    if (details.status == PurchaseStatus.pending) {
      if (!mounted) return;
      setState(() => _busy = true);
      _notices.loading(_upgradeSlot, 'Waiting for the App Store…');
      return;
    }
    if (details.status == PurchaseStatus.error) {
      await _iap.completePurchase(details);
      if (!mounted) return;
      setState(() => _busy = false);
      _notices.error(
        _upgradeSlot,
        details.error?.message ?? 'Purchase failed.',
      );
      return;
    }
    if (details.status == PurchaseStatus.canceled) {
      await _iap.completePurchase(details);
      if (!mounted) return;
      setState(() => _busy = false);
      _notices.clear(_upgradeSlot);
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
      setState(() => _busy = false);
      if (confirmed.ok && confirmed.revoked) {
        _notices.info(
          _upgradeSlot,
          confirmed.message ??
              'Your Plus period ended. You are on Free again.',
        );
        return;
      }
      final message = confirmed.ok
          ? (confirmed.message ?? 'Plus is active on your account.')
          : (confirmed.message ?? 'Could not activate Plus.');
      if (confirmed.ok) {
        _notices.success(_upgradeSlot, message);
      } else {
        _notices.error(_upgradeSlot, message);
      }
    }
  }

  /// Quiet StoreKit restore so renewals refresh expiry and lapses revoke Free.
  Future<void> _refreshAppleEntitlement() async {
    if (!_iosStore) return;
    try {
      await _iap.restorePurchases();
      await _auth.loadProfileInto(session);
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('plan_refresh_entitlement_failed: $e');
    }
  }

  /// Plus → Free is Apple-owned cancel; this sheet explains then opens Manage.
  Future<void> _openSwitchToFree() async {
    if (_busy) return;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      builder: (ctx) => const _SwitchToFreeConfirmSheet(),
    );
    if (confirmed != true || !mounted) return;
    if (_iosStore) {
      await _openManageSubscriptions();
      if (!mounted) return;
      _notices.info(
        _upgradeSlot,
        'After you cancel in Apple Subscriptions, Plus stays until the '
        'period ends — then Free unlocks here automatically.',
      );
      return;
    }
    _notices.info(
      _upgradeSlot,
      'Plus is managed in the iOS App Store. Open Plan on your iPhone to '
      'cancel, or use Manage subscription after Upgrade there.',
    );
  }

  /// Why: the start-now / 14-day cooling-off ack belongs in the payment step
  /// after Upgrade — not as a gate on the Plan list before the member decides.
  Future<void> _openUpgradeConfirm() async {
    if (!_iosStore || _busy) return;
    // Why: never open cooling-off if StoreKit has no product — that path can
    // never show the Apple sheet and felt like a broken Upgrade.
    if (!_iap.canPurchasePlus) {
      _notices.loading(_upgradeSlot, 'Loading Plus from the App Store…');
      await _iap.refreshProducts();
      if (!mounted) return;
      setState(() {});
      if (!_iap.canPurchasePlus) {
        _notices.error(
          _upgradeSlot,
          _iap.lastError ??
              'Plus is not available from the App Store on this device yet.',
        );
        return;
      }
      _notices.clear(_upgradeSlot);
    }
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
    _notices.clear(_restoreSlot);
    setState(() => _busy = true);
    _notices.loading(_upgradeSlot, 'Opening the App Store…');
    final started = await _iap.buyPlusMonthly();
    if (!started && mounted) {
      _sheetWatchdog?.cancel();
      setState(() => _busy = false);
      _notices.error(
        _upgradeSlot,
        _iap.lastError ??
            'Could not start the purchase. Try Restore purchases.',
      );
      return;
    }
    // Why: buyNonConsumable=true only means the request was queued — if the
    // system sheet never appears (unfinished txn), clear the spinner.
    _sheetWatchdog?.cancel();
    _sheetWatchdog = Timer(const Duration(seconds: 45), () {
      if (!mounted || !_busy) return;
      setState(() => _busy = false);
      _notices.error(
        _upgradeSlot,
        'The App Store purchase sheet did not appear. Force-quit gudgide, '
        'reopen, tap Restore purchases, then try Upgrade again.',
      );
    });
  }

  Future<void> _retryLoadPlus() async {
    if (!_iosStore || _busy) return;
    setState(() => _busy = true);
    _notices.loading(_upgradeSlot, 'Loading Plus from the App Store…');
    await _iap.refreshProducts();
    if (!mounted) return;
    setState(() => _busy = false);
    if (_iap.canPurchasePlus) {
      _notices.clear(_upgradeSlot);
      await _openUpgradeConfirm();
    } else {
      _notices.error(
        _upgradeSlot,
        _iap.lastError ?? 'Plus is still unavailable from the App Store.',
      );
    }
  }

  Future<void> _restore() async {
    if (!_iosStore) return;
    _notices.clear(_upgradeSlot);
    setState(() => _busy = true);
    _notices.loading(_restoreSlot, 'Restoring purchases…');
    try {
      await _iap.restorePurchases();
      await _auth.loadProfileInto(session);
      if (!mounted) return;
      setState(() => _busy = false);
      if (isPlusMember(session.profile, roles: session.roles)) {
        _notices.success(_restoreSlot, 'Plus restored on this account.');
      } else {
        _notices.info(
          _restoreSlot,
          'No active Plus subscription found for this Apple ID.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _notices.error(_restoreSlot, 'Restore failed. Try again later.');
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
        final isPlus = isPlusMember(session.profile, roles: session.roles);
        // Why: staff dual-hat can be Plus without a paid tier — Switch to Free
        // only applies when the stored plan is Plus (Apple / pass).
        final billingPlus = session.profile.planTier == PlanTier.plus;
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
                      // Why: three-line tiles default trailing to top; keep
                      // Active / Switch centered with the plan copy.
                      titleAlignment: ListTileTitleAlignment.center,
                      trailing: _PlanActionSwap(
                        duration: animDuration,
                        // Why: paid Plus must still see Free — hide only the
                        // Active badge, never the path back via Apple cancel.
                        child: billingPlus
                            ? _inactivePlanCta(
                                key: const ValueKey('free-switch'),
                                label: 'Switch to Free',
                                onPressed: _busy ? null : _openSwitchToFree,
                                scheme: Theme.of(context).colorScheme,
                              )
                            : _activePlanButton(
                                key: const ValueKey('free-active'),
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
                      // Why: three-line tiles default trailing to top; keep
                      // Active / Upgrade centered with the plan copy.
                      titleAlignment: ListTileTitleAlignment.center,
                      trailing: _PlanActionSwap(
                        duration: animDuration,
                        child: isPlus
                            ? _activePlanButton(
                                key: const ValueKey('plus-active'),
                              )
                            : _iosStore
                                // Why: Active is brand gold; the other plan is
                                // an on-surface outline (white/black by theme).
                                ? _inactivePlanCta(
                                    key: const ValueKey('plus-upgrade'),
                                    label: !_iap.canPurchasePlus
                                        ? 'plus'
                                        : (storePrice == null
                                            ? 'Upgrade'
                                            : 'Upgrade · $storePrice'),
                                    onPressed: _busy
                                        ? null
                                        : (_iap.canPurchasePlus
                                            ? _openUpgradeConfirm
                                            : _retryLoadPlus),
                                    scheme: Theme.of(context).colorScheme,
                                  )
                                : _inactivePlanCta(
                                    key: const ValueKey('plus-ios-only'),
                                    label: 'iOS App Store',
                                    onPressed: null,
                                    scheme: Theme.of(context).colorScheme,
                                  ),
                      ),
                    ),
                    // Why: Upgrade outcomes expand under the plan row that
                    // started the App Store sheet.
                    const InlineNoticeHost(slotId: _upgradeSlot),
                  ],
                ),
              ),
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
                      // Why: Restore outcomes sit under Restore, not Upgrade.
                      const InlineNoticeHost(slotId: _restoreSlot),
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

  /// Current plan badge — brand gold fill.
  static Widget _activePlanButton({required Key key}) {
    return FilledButton(
      key: key,
      style: FilledButton.styleFrom(
        disabledBackgroundColor: GudGideColors.goldBright,
        disabledForegroundColor: Colors.white,
      ),
      onPressed: null,
      child: const Text('Active'),
    );
  }

  /// Non-current plan CTA — on-surface outline (cream/white dark, near-black light).
  static Widget _inactivePlanCta({
    required Key key,
    required String label,
    required VoidCallback? onPressed,
    required ColorScheme scheme,
  }) {
    final outline = scheme.onSurface;
    return OutlinedButton(
      key: key,
      style: OutlinedButton.styleFrom(
        foregroundColor: outline,
        disabledForegroundColor: outline.withValues(alpha: 0.45),
        side: BorderSide(color: outline, width: 1.5),
      ),
      onPressed: onPressed,
      child: Text(label),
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

/// Explains Apple-owned cancel before opening Manage subscription.
class _SwitchToFreeConfirmSheet extends StatelessWidget {
  const _SwitchToFreeConfirmSheet();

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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppSheetHeader(
                  title: 'Switch to Free',
                  subtitle: 'Cancel Plus in Apple Subscriptions',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Apple manages Plus billing. To move back to Free:',
                        style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '1. Open Apple Subscriptions and cancel gudgide Plus.\n'
                        '2. Keep Plus features until the current period ends.\n'
                        '3. After that, Plan shows Free as Active — Stage 1, '
                        'Discover, Lounge, and starter AI stay available.',
                        style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('Open Apple Subscriptions'),
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text('Keep Plus'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
          child: SingleChildScrollView(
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
                            const SizedBox(height: 12),
                            Text(
                              'What you get',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final line
                                in PlusPlanBenefits.upgradeSheetLines) ...[
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 2,
                                        right: 8,
                                      ),
                                      child: Icon(
                                        Icons.check_rounded,
                                        size: 18,
                                        color: scheme.primary,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        line,
                                        style:
                                            theme.textTheme.bodyMedium?.copyWith(
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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
      ),
    );
  }
}
