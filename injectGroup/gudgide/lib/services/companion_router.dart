import 'package:gudgide/widgets/bot_avatar.dart';

/// Which companion should speak for a user message.
///
/// Why: General owns onboarding and everyday questions; Agency only joins when
/// the topic needs travel-agency operational expertise (bookings, appointments,
/// travel logistics) — not for every post-onboarding bubble.
enum GuideCompanion { general, agency }

/// Keyword companion hint for the Vertex Gemini agent (not the reply engine).
/// Functions mirror this regex; the model may override with a reason in JSON.
abstract final class CompanionRouter {
  /// Travel-agency expertise: bookings, appointments, logistics, packaging.
  /// Factual “what is a CAS?” stays with General via GOV.UK citations.
  static final _agencyTopic = RegExp(
    r'\b('
    r'travel\s+agenc(?:y|ies)|travel\s+agent|'
    r'book(?:ing|ed)?\s+(?:a\s+)?(?:flight|flights|ticket|tickets|hotel|hotels|travel)|'
    r'(?:flight|flights|airfare|itinerary|ticket|tickets)\b|'
    r'(?:airport\s+)?(?:pick[- ]?up|meet\s*(?:&|and)\s*greet)|'
    r'biometrics?\s+(?:appointment|booking|vfs|tls)|'
    r'(?:book|schedule|arrange)\s+(?:biometrics?|tb\s*test|tuberculosis)|'
    r'tb\s*test\s+(?:appointment|booking|clinic)|'
    r'visa\s+(?:appointment|application\s+pack|docs?\s+pack|packaging)|'
    r'(?:submit|send)\s+(?:my\s+)?(?:documents?|docs|visa\s+pack)|'
    r'pre[- ]?departure\s+(?:travel|flight|packing)|'
    r'accommodation\s+booking|'
    r'cos\s+(?:assigned|assign)|cas\s+(?:received|issued)'
    r')\b',
    caseSensitive: false,
  );

  static GuideCompanion forMessage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return GuideCompanion.general;
    if (_agencyTopic.hasMatch(trimmed)) return GuideCompanion.agency;
    return GuideCompanion.general;
  }

  static BotShape shapeFor(GuideCompanion companion) =>
      companion == GuideCompanion.agency ? BotShape.circle : BotShape.square;

  static String authorLabel(GuideCompanion companion, {required bool hitl}) {
    if (hitl) return 'gudgide AI · Human escalation';
    return companion == GuideCompanion.agency
        ? 'gudgide AI · Agency'
        : 'gudgide AI · General';
  }
}
