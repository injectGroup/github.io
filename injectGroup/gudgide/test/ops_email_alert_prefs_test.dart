import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';

void main() {
  test('catalog has stable ids and defaults every category on', () {
    expect(kOpsEmailAlertCategories, isNotEmpty);
    final prefs = opsEmailPrefsWithDefaults(null);
    for (final c in kOpsEmailAlertCategories) {
      expect(prefs[c.id], isTrue, reason: c.id);
    }
  });

  test('explicit false wins; missing keys stay on', () {
    final prefs = opsEmailPrefsWithDefaults({
      'escalation': false,
      'feedback': true,
    });
    expect(prefs['escalation'], isFalse);
    expect(prefs['feedback'], isTrue);
    expect(prefs['moderation'], isTrue);
    expect(prefs['reports'], isTrue);
  });
}
