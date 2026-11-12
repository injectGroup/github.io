import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/app_shell.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/firebase_options.dart';
import 'package:gudgide/services/location_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } catch (e, st) {
    // Why: allow local UI work if Firebase SDK init fails (rules/network); log for ops.
    debugPrint('Firebase init failed: $e\n$st');
  }
  runApp(GudGuideApp(firebaseReady: firebaseReady));
}

class GudGuideApp extends StatefulWidget {
  GudGuideApp({
    super.key,
    required this.firebaseReady,
    ThemeController? themeController,
    SessionState? session,
    this.locationGate,
  })  : themeController = themeController ?? ThemeController(),
        session = session ?? SessionState();

  final bool firebaseReady;
  final ThemeController themeController;
  final SessionState session;
  final LocationGateClient? locationGate;

  @override
  State<GudGuideApp> createState() => _GudGuideAppState();
}

class _GudGuideAppState extends State<GudGuideApp> {
  @override
  void dispose() {
    widget.themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.themeController,
      builder: (context, _) {
        return MaterialApp(
          title: GudGuideLegal.brand,
          debugShowCheckedModeBanner: false,
          theme: GudGuideTheme.light(),
          darkTheme: GudGuideTheme.dark(),
          themeMode: widget.themeController.mode,
          home: AppShell(
            session: widget.session,
            themeController: widget.themeController,
            locationGate: widget.locationGate,
          ),
          builder: (context, child) {
            final content = child ?? const SizedBox.shrink();
            // Why: brand + operators already live in Help / legal docs; no ready-state watermark.
            if (widget.firebaseReady) return content;
            return Banner(
              message: 'offline-firebase',
              location: BannerLocation.topEnd,
              color: GudGuideColors.primary,
              child: content,
            );
          },
        );
      },
    );
  }
}
