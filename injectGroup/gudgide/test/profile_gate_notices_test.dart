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
      contains('Complete your profile'),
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
    expect(
      message,
      'Complete your profile to see this communication. '
      'Open Profile to finish verification.',
    );
  });

  test('isGated follows canJoinCommunityChat', () {
    final session = incompleteSession();
    expect(ProfileGateNotices.isGated(session), isTrue);
    session.setIdentityLevel(100);
    expect(ProfileGateNotices.isGated(session), isFalse);
  });
}
