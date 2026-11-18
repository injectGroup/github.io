import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/strike_policy.dart';

void main() {
  test('three strikes: warning, final warning, ban', () {
    expect(kMaxStrikes, 3);
    expect(strikeStageFor(1), StrikeStage.warning);
    expect(strikeStageFor(2), StrikeStage.finalWarning);
    expect(strikeStageFor(3), StrikeStage.banned);
  });

  test('StrikeResult parses the moderateMessage callable payload', () {
    final result = StrikeResult.fromMap({
      'counted': true,
      'strikeCount': 2,
      'banned': false,
      'trustScore': 30.0,
      'notice': 'Final warning',
      'reason': 'contact_exfiltration',
    });
    expect(result.counted, isTrue);
    expect(result.stage, StrikeStage.finalWarning);
    expect(result.trustScore, 30.0);
  });

  test('session mirrors a server strike: count, trust score, ban', () {
    final session = SessionState();
    session.applyStrikeResult(
      const StrikeResult(
        counted: true,
        strikeCount: 1,
        banned: false,
        trustScore: 40,
        notice: 'Warning',
      ),
    );
    expect(session.banStrikes, 1);
    expect(session.banned, isFalse);
    expect(session.profile.reputation.strikes, 1);
    expect(session.profile.reputation.trustScore, 40);

    session.applyStrikeResult(
      const StrikeResult(
        counted: true,
        strikeCount: kMaxStrikes,
        banned: true,
        trustScore: 20,
        notice: 'Banned',
      ),
    );
    expect(session.banned, isTrue);
    expect(session.canJoinCommunityChat, isFalse);
  });

  test('a strike the server did not count leaves the session untouched', () {
    final session = SessionState();
    session.applyStrikeResult(
      const StrikeResult(
        counted: false,
        strikeCount: 1,
        banned: false,
        trustScore: 40,
        notice: 'Repeat inside cooldown',
      ),
    );
    expect(session.banStrikes, 0);
    expect(session.flags, isEmpty);
  });

  test('restored strike state survives; sign-out clears it', () {
    final session = SessionState();
    session.applyModerationState(strikes: 2, banned: false);
    expect(session.banStrikes, 2);
    session.resetForSignedOut();
    expect(session.banStrikes, 0);
    expect(session.banned, isFalse);
  });
}
