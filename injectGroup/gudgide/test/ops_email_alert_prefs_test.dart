import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';

void main() {
  test('catalog has stable ids and defaults every category off for staff', () {
    expect(kOpsEmailAlertCategories, isNotEmpty);
    final prefs = opsEmailPrefsWithDefaults(null);
    for (final c in kOpsEmailAlertCategories) {
      expect(prefs[c.id], isFalse, reason: c.id);
    }
  });

  test('explicit true wins; missing keys stay off', () {
    final prefs = opsEmailPrefsWithDefaults({
      'escalation': true,
      'feedback': false,
    });
    expect(prefs['escalation'], isTrue);
    expect(prefs['feedback'], isFalse);
    expect(prefs['moderation'], isFalse);
    expect(prefs['reports'], isFalse);
    expect(prefs['signup'], isFalse);
    expect(prefs['payment'], isFalse);
  });

  test('adminNoticeCategoryForType maps emitters to ops prefs', () {
    expect(adminNoticeCategoryForType('signup'), 'signup');
    expect(adminNoticeCategoryForType('otp_sent'), 'signup');
    expect(adminNoticeCategoryForType('payment'), 'payment');
    expect(adminNoticeCategoryForType('subscription'), 'payment');
    expect(adminNoticeCategoryForType('feedback'), 'feedback');
    expect(adminNoticeCategoryForType('moderation_flag'), 'moderation');
    expect(adminNoticeCategoryForType('ai_reply_report'), 'reports');
    expect(adminNoticeCategoryForType('knowledge_review'), 'knowledge');
    expect(adminNoticeCategoryForType('account_deletion'), 'deletion');
    expect(adminNoticeCategoryForType('escalation'), 'escalation');
  });

  test('staffMaySeeAdminNoticeCategory requires explicit true', () {
    final prefs = opsEmailPrefsWithDefaults({'signup': true});
    expect(
      staffMaySeeAdminNoticeCategory(prefs: prefs, category: 'signup'),
      isTrue,
    );
    expect(
      staffMaySeeAdminNoticeCategory(prefs: prefs, category: 'payment'),
      isFalse,
    );
  });

  test('hasSavedOpsEmailPrefs requires a non-empty map', () {
    expect(hasSavedOpsEmailPrefs(null), isFalse);
    expect(hasSavedOpsEmailPrefs({}), isFalse);
    expect(hasSavedOpsEmailPrefs({'opsEmailAlerts': null}), isFalse);
    expect(hasSavedOpsEmailPrefs({'opsEmailAlerts': <String, dynamic>{}}), isFalse);
    expect(
      hasSavedOpsEmailPrefs({
        'opsEmailAlerts': {'signup': true},
      }),
      isTrue,
    );
  });

  test('opsEmailPrefsAllOn enables every catalog category', () {
    final prefs = opsEmailPrefsAllOn();
    for (final c in kOpsEmailAlertCategories) {
      expect(prefs[c.id], isTrue, reason: c.id);
    }
  });
}
