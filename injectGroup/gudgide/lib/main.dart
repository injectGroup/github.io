import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/app_shell.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/firebase_options.dart';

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

class GudGuideApp extends StatelessWidget {
  GudGuideApp({super.key, required this.firebaseReady});

  final bool firebaseReady;
  final SessionState session = SessionState();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: GudGuideLegal.brand,
      debugShowCheckedModeBanner: false,
      theme: GudGuideTheme.light(),
      home: AppShell(session: session),
      builder: (context, child) {
        return Banner(
          message: firebaseReady ? 'gudgide' : 'offline-firebase',
          location: BannerLocation.topEnd,
          color: firebaseReady
              ? const Color(0xFF1B3A2F)
              : const Color(0xFFC45C26),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
