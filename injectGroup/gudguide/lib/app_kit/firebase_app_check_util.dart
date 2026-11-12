import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

Future<void> initializeFirebaseAppCheck() async {
  if (Firebase.apps.isEmpty) {
    debugPrint(
      'Firebase App Check skipped: Firebase not initialized (local-only).',
    );
    return;
  }

  // Re-enable with goodguid Firebase / reCAPTCHA keys when hosting is linked.
  await FirebaseAppCheck.instance.activate(
    webProvider: ReCaptchaV3Provider(''),
    androidProvider: AndroidProvider.playIntegrity,
  );
}
