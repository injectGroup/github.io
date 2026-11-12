import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../auth_manager.dart';
import '../base_auth_user_provider.dart';
import '../../app_kit/app_util.dart';

import '/backend/backend.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:stream_transform/stream_transform.dart';
import 'facebook_auth.dart';
import 'firebase_auth_manager.dart';

export 'firebase_auth_manager.dart';

bool get isFirebaseReady => Firebase.apps.isNotEmpty;

final _authManager = FirebaseAuthManager();
FirebaseAuthManager get authManager => _authManager;

String get currentUserEmail =>
    currentUserDocument?.email ?? currentUser?.email ?? '';

String get currentUserUid => currentUser?.uid ?? '';

String get currentUserDisplayName =>
    currentUserDocument?.displayName ?? currentUser?.displayName ?? '';

String get currentUserPhoto =>
    currentUserDocument?.photoUrl ?? currentUser?.photoUrl ?? '';

String get currentPhoneNumber =>
    currentUserDocument?.phoneNumber ?? currentUser?.phoneNumber ?? '';

String get currentJwtToken => _currentJwtToken ?? '';

bool get currentUserEmailVerified => currentUser?.emailVerified ?? false;

/// Create a Stream that listens to the current user's JWT Token, since Firebase
/// generates a new token every hour.
String? _currentJwtToken;
final jwtTokenStream = isFirebaseReady
    ? FirebaseAuth.instance
        .idTokenChanges()
        .map((user) async => _currentJwtToken = await user?.getIdToken())
        .asBroadcastStream()
    : Stream<Future<String?>>.value(Future<String?>.value(null))
        .asBroadcastStream();

DocumentReference? get currentUserReference =>
    loggedIn ? UsersRecord.collection.doc(currentUser!.uid) : null;

UsersRecord? currentUserDocument;
final authenticatedUserStream = isFirebaseReady
    ? FirebaseAuth.instance
        .authStateChanges()
        .map<String>((user) => user?.uid ?? '')
        .switchMap(
          (uid) => uid.isEmpty
              ? Stream.value(null)
              : UsersRecord.getDocument(UsersRecord.collection.doc(uid))
                  .handleError((_) {}),
        )
        .map((user) {
        currentUserDocument = user;

        return currentUserDocument;
      }).asBroadcastStream()
    : Stream<UsersRecord?>.value(null).asBroadcastStream();

class AuthUserStreamWidget extends StatelessWidget {
  const AuthUserStreamWidget({Key? key, required this.builder})
      : super(key: key);

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: authenticatedUserStream,
        builder: (context, _) => builder(context),
      );
}
