import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:rxdart/rxdart.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../base_auth_user_provider.dart';

export '../base_auth_user_provider.dart';

class GoodGuidFirebaseUser extends BaseAuthUser {
  GoodGuidFirebaseUser(this.user);
  User? user;
  bool get loggedIn => user != null;

  @override
  AuthUserInfo get authUserInfo => AuthUserInfo(
        uid: user?.uid,
        email: user?.email,
        displayName: user?.displayName,
        photoUrl: user?.photoURL,
        phoneNumber: user?.phoneNumber,
      );

  @override
  Future? delete() => user?.delete();

  @override
  Future? updateEmail(String email) async {
    await user?.verifyBeforeUpdateEmail(email);
  }

  @override
  Future? updatePassword(String newPassword) async {
    await user?.updatePassword(newPassword);
  }

  @override
  Future? sendEmailVerification() => user?.sendEmailVerification();

  @override
  bool get emailVerified {
    // Reloads the user when checking in order to get the most up to date
    // email verified status.
    if (loggedIn && !user!.emailVerified) {
      refreshUser();
    }
    return user?.emailVerified ?? false;
  }

  @override
  Future refreshUser() async {
    // No DEFAULT Firebase app while host/ship is local-only — skip reload.
    if (Firebase.apps.isEmpty) {
      return;
    }
    await FirebaseAuth.instance.currentUser
        ?.reload()
        .then((_) => user = FirebaseAuth.instance.currentUser);
  }

  static BaseAuthUser fromUserCredential(UserCredential userCredential) =>
      fromFirebaseUser(userCredential.user);
  static BaseAuthUser fromFirebaseUser(User? user) => GoodGuidFirebaseUser(user);
}

Stream<BaseAuthUser> goodGuidFirebaseUserStream() {
  if (Firebase.apps.isEmpty) {
    currentUser = GoodGuidFirebaseUser(null);
    return Stream<BaseAuthUser>.value(currentUser!);
  }

  return FirebaseAuth.instance
      .authStateChanges()
      .debounce((user) => user == null && !loggedIn
          ? TimerStream(true, const Duration(seconds: 1))
          : Stream.value(user))
      .map<BaseAuthUser>(
    (user) {
      currentUser = GoodGuidFirebaseUser(user);
      if (!kIsWeb) {
        FirebaseCrashlytics.instance.setUserIdentifier(user?.uid ?? '');
      }
      return currentUser!;
    },
  );
}
