import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Local-only bootstrap: deleted legacy Firebase app configs were removed.
/// Link a real goodguid Firebase project, then restore platform config files
/// (`google-services.json`, `GoogleService-Info.plist`) and options below.
Future<void> initFirebase() async {
  if (Firebase.apps.isNotEmpty) {
    return;
  }

  // Do not call Firebase.initializeApp with deleted-project credentials.
  debugPrint(
    'Firebase init skipped: no goodguid Firebase app config linked '
    '(host/ship local-only). Connect Firebase before enabling auth/data.',
  );
}
