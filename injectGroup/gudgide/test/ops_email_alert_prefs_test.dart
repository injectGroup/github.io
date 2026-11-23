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
}
