import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/app_shell.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/firebase_options.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/fcm_push_service.dart';
import 'package:gudgide/services/iap_service.dart';
import 'package:gudgide/services/location_gate.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/vpn_risk_client.dart';
import 'package:gudgide/widgets/bot_presence.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Why: prefer SK1 before first InAppPurchase.instance so unfinished SK2
  // transactions cannot swallow the Plus purchase sheet.
  await IapService.preferStoreKit1BeforeRegister();
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Why: Tier 1 chat cost guard — reopen from cache instead of re-downloading.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    if (!kIsWeb) {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    }
    firebaseReady = true;
  } catch (e, st) {
    // Why: allow local UI work if Firebase SDK init fails (rules/network); log for ops.
    debugPrint('Firebase init failed: $e\n$st');
  }
  // Why: Apple requires purchaseStream subscription as early as possible so
  // unfinished Plus txns are drained before Plan → Upgrade.
  unawaited(IapService.instance.bootstrap());
  runApp(GudGideApp(firebaseReady: firebaseReady));
}

class GudGideApp extends StatefulWidget {
  GudGideApp({
    super.key,
    required this.firebaseReady,
    ThemeController? themeController,
    SessionState? session,
    BotPresence? botPresence,
    this.locationGate,
    this.vpnRiskClient,
    this.accountAuth,
    this.ragClient,
  })  : themeController = themeController ?? ThemeController(),
        session = session ?? SessionState(),
        botPresence = botPresence ?? BotPresence();

  final bool firebaseReady;
  final ThemeController themeController;
  final SessionState session;
  final BotPresence botPresence;
  final LocationGateClient? locationGate;
  final VpnRiskClient? vpnRiskClient;
  final AccountAuthClient? accountAuth;
  final RagClient? ragClient;

  @override
  State<GudGideApp> createState() => _GudGideAppState();
}

class _GudGideAppState extends State<GudGideApp> {
  @override
  void dispose() {
    widget.themeController.dispose();
    widget.botPresence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BotPresenceScope(
      presence: widget.botPresence,
      child: ListenableBuilder(
        listenable: widget.themeController,
        builder: (context, _) {
          // Why: resolve before MaterialApp so LiquidGlass matches ThemeMode
          // (system follows platform; light/dark use brandAccent for that mode).
          final platformBright =
              MediaQueryData.fromView(View.of(context)).platformBrightness;
          final brightness = switch (widget.themeController.mode) {
            ThemeMode.light => Brightness.light,
            ThemeMode.dark => Brightness.dark,
            ThemeMode.system => platformBright,
          };
          final accent = GudGideTheme.brandAccent(brightness);
          final inactive = brightness == Brightness.dark
              ? GudGideTheme.darkScheme.onSurfaceVariant
              : GudGideTheme.lightScheme.onSurfaceVariant;
          return LiquidGlassThemeScope(
            // Why: glass chrome should tint with Gudgide brand, not package blue.
            theme: LiquidGlassTheme(
              activeColor: accent,
              inactiveColor: inactive,
              fallbackTintLight: const Color(0x59FFFFFF),
              fallbackTintDark: const Color(0x66000000),
            ),
            child: MaterialApp(
              title: GudGideLegal.brand,
              debugShowCheckedModeBanner: false,
              theme: GudGideTheme.light(),
              darkTheme: GudGideTheme.dark(),
              themeMode: widget.themeController.mode,
              // Why: hides native UITabBar on pushed routes without per-route wiring.
              navigatorObservers: [
                LiquidGlassNavigatorObserver.instance,
              ],
              home: AppShell(
                session: widget.session,
                themeController: widget.themeController,
                locationGate: widget.locationGate,
                vpnRiskClient: widget.vpnRiskClient,
                accountAuth: widget.accountAuth,
                ragClient: widget.ragClient,
                firebaseReady: widget.firebaseReady,
              ),
              builder: (context, child) {
                final content = child ?? const SizedBox.shrink();
                // Why: translucent listener so taps anywhere steer AI gaze without
                // stealing button hits (child still receives the pointer).
                // Why: Grok-like follow — thumb drag / hover continuously steers
                // the companion turn, not only the initial tap.
                final gazed = Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (event) {
                    widget.botPresence.lookAtGlobal(event.position);
                  },
                  onPointerMove: (event) {
                    widget.botPresence.lookAtGlobal(event.position);
                  },
                  onPointerHover: (event) {
                    widget.botPresence.lookAtGlobal(event.position);
                  },
                  child: content,
                );
                // Why: notices drop from the top, above routes, sheets and nav.
                final hosted = TopNoticeHost(child: gazed);
                if (widget.firebaseReady) return hosted;
                return Banner(
                  message: 'offline mode',
                  location: BannerLocation.topEnd,
                  color: GudGideColors.primary,
                  child: hosted,
                );
              },
            ),
          );
        },
      ),
    );
  }
}
