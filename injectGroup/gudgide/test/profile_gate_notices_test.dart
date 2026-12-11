import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/profile_gate_notices.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';

void main() {
  SessionState incompleteSession() {
    final session = SessionState()
      ..onboardingComplete = true
      ..corridor = Corridor.uk;
    session.applyProfile(
      UserProfile(
        uid: 'u-gate',
        fullLegalName: 'Gate User',
        email: 'gate@example.com',
        emailVerified: true,
      ),
    );
    return session;
  }

  SessionState accountReadySession() {
    final session = SessionState()
      ..onboardingComplete = true
      ..corridor = Corridor.uk;
    session.applyProfile(
      UserProfile(
        uid: 'u-account',
        fullLegalName: 'Account Ready',
        email: 'ready@example.com',
        emailVerified: true,
        phoneUk: '+447700900123',
        ukFullAddress: '1 Test Street, London SW1A 1AA',
      ),
    );
    return session;
  }

  test('lead lines tell the member to complete their profile', () {
    expect(
      ProfileGateNotices.leadFor(ProfileGateReason.openNotification),
      contains('Complete your profile'),
    );
    expect(
      ProfileGateNotices.leadFor(ProfileGateReason.openCommunication),
      contains('Complete your profile'),
    );
    expect(
      ProfileGateNotices.leadFor(ProfileGateReason.joinCommunity),
      contains('interact with other people'),
    );
    expect(
      ProfileGateNotices.leadFor(ProfileGateReason.joinCommunity),
      contains('protect you and others'),
    );
    expect(
      ProfileGateNotices.leadFor(ProfileGateReason.openPrivateAi),
      contains('Private AI'),
    );
  });

  test('messageFor includes gap sentence when identity items are missing', () {
    final session = incompleteSession();
    final message = ProfileGateNotices.messageFor(
      session: session,
      reason: ProfileGateReason.openNotification,
    );
    expect(
      message,
      startsWith('Complete your profile to open this notification.'),
    );
    expect(message, contains('United Kingdom'));
    expect(message, contains('still need finishing'));
  });

  test('community gate offers in-chat ID or Profile when only ID docs missing',
      () {
    final session = accountReadySession();
    expect(session.canUsePrivateAi, isTrue);
    expect(session.canJoinCommunityChat, isFalse);
    final message = ProfileGateNotices.messageFor(
      session: session,
      reason: ProfileGateReason.joinCommunity,
    );
    expect(message, contains('interact with other people'));
    expect(message, contains('UK ID type, number and photo'));
    expect(message, contains('Settings'));
  });

  test('Private AI gate uses account gaps only — not government ID', () {
    final session = incompleteSession();
    final message = ProfileGateNotices.messageFor(
      session: session,
      reason: ProfileGateReason.openPrivateAi,
    );
    expect(message, contains('Private AI'));
    expect(message, contains('UK phone'));
    expect(message, isNot(contains('UK ID type')));
  });

  test('messageFor falls back when gap sentence is null', () {
    final session = SessionState()
      ..onboardingComplete = true
      ..corridor = Corridor.nigeria;
    // Complete NG identity fields → no gap sentence.
    session.applyProfile(
      UserProfile(
        uid: 'u-complete',
        fullLegalName: 'Complete User',
        email: 'done@example.com',
        emailVerified: true,
        phoneNg: '+2348012345678',
        ngFullAddress: '12 Lagos Road, Lagos',
        nin: '12345678901',
        ninImageUrl: 'https://example.com/nin.jpg',
      ),
    );
    expect(session.profile.identityGapSentence(Corridor.nigeria), isNull);
    // Still show the fallback when a caller asks for copy (e.g. transient gate).
    session.setIdentityLevel(80);
    final message = ProfileGateNotices.messageFor(
      session: session,
      reason: ProfileGateReason.openCommunication,
    );
    expect(message, contains('Complete your profile to see this communication.'));
    expect(message, contains('Open Profile'));
  });

  test('isGated follows canJoinCommunityChat', () {
    final session = incompleteSession();
    expect(ProfileGateNotices.isGated(session), isTrue);
    session.setIdentityLevel(100);
    expect(ProfileGateNotices.isGated(session), isFalse);
  });

  test('session helpers split account-ready vs community-ready', () {
    final session = accountReadySession();
    expect(session.needsAccountBasics, isFalse);
    expect(session.needsCommunityIdentity, isTrue);
    expect(session.needsRegistration, isTrue);
    expect(session.canUsePrivateAi, isTrue);
    expect(session.canJoinCommunityChat, isFalse);
  });
}
