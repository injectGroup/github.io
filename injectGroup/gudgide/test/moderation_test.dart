import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/moderation.dart';

void main() {
  test('flags contact exfiltration patterns', () {
    expect(ModerationService.looksLikeContactExfil('whatsapp me'), isTrue);
    expect(ModerationService.looksLikeContactExfil('hello team'), isFalse);
  });

  test('flags personal advice triggers for HITL', () {
    expect(ModerationService.looksLikePersonalAdvice('will I get a visa?'), isTrue);
    expect(ModerationService.looksLikePersonalAdvice('what is a CAS?'), isFalse);
  });

  test('flags soft PII and solicitation for the caution gate', () {
    expect(
      ModerationService.looksLikeSoftPii('What is your passport number?'),
      isTrue,
    );
    expect(
      ModerationService.looksLikeSolicitation('Please send me money today'),
      isTrue,
    );
    expect(ModerationService.looksLikeSoftPii('How long is a CAS?'), isFalse);
  });
}
