import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

final _googleSignIn = GoogleSignIn.instance;
bool _googleSignInInitialized = false;

Future<void> _initializeGoogleSignIn() async {
  if (_googleSignInInitialized) {
    return;
  }
  await _googleSignIn.initialize();
  _googleSignInInitialized = true;
}

Future<UserCredential?> googleSignInFunc() async {
  if (kIsWeb) {
    // Once signed in, return the UserCredential
    return await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
  }

  await _initializeGoogleSignIn();
  await signOutWithGoogle().catchError((_) => null);
  final GoogleSignInAccount account;
  try {
    account = await _googleSignIn.authenticate(
      scopeHint: const ['profile', 'email'],
    );
  } on GoogleSignInException {
    return null;
  }
  final auth = account.authentication;
  if (auth.idToken == null) {
    return null;
  }
  final credential = GoogleAuthProvider.credential(idToken: auth.idToken);
  return FirebaseAuth.instance.signInWithCredential(credential);
}

Future signOutWithGoogle() async {
  await _initializeGoogleSignIn();
  return _googleSignIn.signOut();
}
