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
  bool _startNowAck = false;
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

  Future<void> _buyPlus() async {
    if (!_iosStore) return;
    if (!_startNowAck) {
      setState(() {
        _statusLine =
            'Tick the box to start Plus now. Your 14-day cooling-off refund '
            'is reduced by days already used.';
      });
      return;
    }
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(
                _iosStore
                    ? 'Choose Free or gudgide Plus. Plus is an auto-renewing '
                        'App Store subscription. Cancel any time in Settings → '
                        'Apple ID → Subscriptions.'
                    : 'Choose how you want to use gudgide. Plus subscriptions '
                        'are purchased in the iOS app via the App Store. '
                        'Corridor: ${PaymentsService.label(gateway)}.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  title: const Text('Free'),
                  subtitle: Text(
                    'Onboarding, Journey Stage 1, Discover directory, Community '
                    'Lounge peer chat, general AI facts, and '
                    '${AiAllowance.starterCredits} one-time starter AI credits '
                    '(then human-only Lounge until Plus).',
                  ),
                  isThreeLine: true,
                  trailing: _PlanActionSwap(
                    duration: animDuration,
                    child: isPlus
                        ? const SizedBox.shrink(key: ValueKey('free-hidden'))
                        : _goldCurrentButton(
                            key: const ValueKey('free-current'),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  title: const Text('gudgide Plus'),
                  subtitle: Text(
                    'Journey Stages 2–7, Journey chat rooms, Community Lounge, '
                    '${AiAllowance.plusMonthlyMessages} AI guide messages a '
                    'month, document checks, Smart Notes and reminders · '
                    '$priceLine',
                  ),
                  isThreeLine: true,
                  trailing: _PlanActionSwap(
                    duration: animDuration,
                    child: isPlus
                        ? _goldCurrentButton(
                            key: const ValueKey('plus-current'),
                          )
                        : _iosStore
                            ? FilledButton(
                                key: const ValueKey('plus-upgrade'),
                                onPressed: _busy ? null : _buyPlus,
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
              ),
              if (_iosStore && !isPlus) ...[
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _startNowAck,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _startNowAck = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    'Start Plus now. I understand that if I cancel within 14 '
                    'days, any refund is reduced by the days already used '
                    '(App Store refunds follow Apple’s policy).',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
              // Why: Guideline 3.1.2 — Privacy + Terms must be reachable from
              // the subscription surface before / after purchase.
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 0,
                children: [
                  TextButton(
                    onPressed: () => LegalDocumentScreen.open(
                      context,
                      LegalDocKind.privacy,
                    ),
                    child: const Text('Privacy Policy'),
                  ),
                  TextButton(
                    onPressed: () => LegalDocumentScreen.open(
                      context,
                      LegalDocKind.terms,
                    ),
                    child: const Text('Terms of Use'),
                  ),
                  if (_iosStore)
                    TextButton(
                      onPressed: _busy ? null : _restore,
                      child: const Text('Restore purchases'),
                    ),
                  if (_iosStore && isPlus)
                    TextButton(
                      onPressed: _openManageSubscriptions,
                      child: const Text('Manage subscription'),
                    ),
                ],
              ),
              if (_statusLine != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusLine!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
              if (_busy) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 12),
              StreamBuilder<Map<String, dynamic>?>(
                stream: _usage,
                builder: (context, snap) {
                  final left = AiAllowance.creditsLeft(
                    session.profile.planTier,
                    snap.data,
                    now: DateTime.now(),
                  );
                  return Text(
                    isPlus
                        ? 'AI messages left this month: $left'
                        : 'Starter AI credits left: $left',
                    style: Theme.of(context).textTheme.titleSmall,
                  );
                },
              ),
              if (FeatureFlags.advisors) ...[
                const SizedBox(height: 24),
                Text(
                  'Advisor session',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Book a paid human advisor checkpoint for personalised route questions. '
                  'This is separate from Plus.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () async {
                    final intent = PaymentsService.createCheckoutIntent(
                      region: session.paymentRegion,
                      product: 'advisor_session',
                      amountMinor:
                          session.paymentRegion == 'UK' ? 9900 : 7500000,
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
                          'Advisor intent ready · ${intent['currency']} ${intent['amountMinor']}. '
                          'Team notified at team@gudgide.com.',
                        ),
                      ),
                    );
                  },
                  child: const Text('Book advisor'),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                'Billing corridor',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  session.corridor.name == 'uk' ? 'United Kingdom' : 'Nigeria',
                ),
                subtitle: Text(
                  _iosStore
                      ? 'App Store (Apple) · ${PaymentsService.label(gateway)} guidance'
                      : PaymentsService.label(gateway),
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
