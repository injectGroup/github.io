import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/user_profile.dart';

void main() {
  final now = DateTime.utc(2026, 11, 18, 12);

  UserProfile withMeta(String field, FieldMeta meta) =>
      UserProfile(fieldMeta: {field: meta});

  test('unconfirmed legacy fields stay editable', () {
    for (final field in ProfileChangePolicy.rules.keys) {
      expect(
        ProfileChangePolicy.evaluate(field, UserProfile(), now: now).allowed,
        isTrue,
        reason: field,
      );
    }
  });

  test('identity numbers and documents lock after confirm', () {
    final profile = withMeta(ProfileField.nin, FieldMeta(confirmedAt: now));
    final decision =
        ProfileChangePolicy.evaluate(ProfileField.nin, profile, now: now);
    expect(decision.allowed, isFalse);
    expect(decision.needsSupport, isTrue);
    expect(decision.rule, ChangeRuleKind.lockedAfterConfirm);
  });

  test('legal name can be corrected once', () {
    final first = withMeta(
      ProfileField.fullLegalName,
      const FieldMeta(changeCount: 0),
    );
    expect(
      ProfileChangePolicy.evaluate(ProfileField.fullLegalName, first).allowed,
      isTrue,
    );
    final second = withMeta(
      ProfileField.fullLegalName,
      FieldMeta(confirmedAt: now, changeCount: 1),
    );
    expect(
      ProfileChangePolicy.evaluate(ProfileField.fullLegalName, second).allowed,
      isFalse,
    );
  });

  test('phone cooldown lasts 30 days from confirm', () {
    final profile = withMeta(
      ProfileField.phoneUk,
      FieldMeta(confirmedAt: now, changeCount: 1),
    );
    final during = ProfileChangePolicy.evaluate(
      ProfileField.phoneUk,
      profile,
      now: now.add(const Duration(days: 29)),
    );
    expect(during.allowed, isFalse);
    expect(during.needsSupport, isFalse);
    expect(during.unlockAt, now.add(const Duration(days: 30)));

    final after = ProfileChangePolicy.evaluate(
      ProfileField.phoneUk,
      profile,
      now: now.add(const Duration(days: 30)),
    );
    expect(after.allowed, isTrue);
  });

  test('fields without a rule are always editable', () {
    expect(
      ProfileChangePolicy.evaluate('profilePhotoUrl', UserProfile()).allowed,
      isTrue,
    );
  });

  test('formatDate is unambiguous', () {
    expect(ProfileChangePolicy.formatDate(DateTime(2026, 12, 3)), '3 Dec 2026');
  });

  test('fieldMeta is read from Firestore data but never written back', () {
    final loaded = UserProfile.fromFirestore({
      'fieldMeta': {
        'nin': {'confirmedAt': now, 'changeCount': 1},
      },
    });
    expect(loaded.metaFor('nin').confirmedAt, now);
    expect(loaded.metaFor('nin').changeCount, 1);
    expect(loaded.metaFor('phoneUk').confirmedAt, isNull);
    expect(loaded.toFirestore().containsKey('fieldMeta'), isFalse);
    expect(loaded.toFirestore().containsKey('email'), isFalse);
  });
}
