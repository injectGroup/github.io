/// AI processing consent: the wording, the version, and how a yes/no reply is read.
///
/// Why: the guide sends what members type to Google Vertex AI. Apple guideline
/// 5.1.2(i) needs a clear, explicit permission before that happens, so the
/// guide stays silent until the member agrees.
library;

/// Bump when the notice or the AI processor changes, so every member is asked
/// again. The server checks this same value (functions/lib/aiConsent.js).
const String aiConsentVersion = '2026-11-19';

/// Error message the server sends when a call arrives without valid consent.
/// Must match `AI_CONSENT_REQUIRED` in functions/lib/aiConsent.js.
const String aiConsentRequiredMessage = 'ai_consent_required';

/// Companion display name used in the consent prompt.
const String aiConsentCompanionName = 'gudgide companion AI';

enum AiConsentReply { agree, decline, unclear }

/// Fixed copy shown in chat. None of it is written by the model.
abstract final class AiConsentCopy {
  /// Typed-reply version, shown in chat when a member has not agreed yet.
  /// Why: no vendor name here. The privacy policy names the AI provider.
  static const String prompt =
      'I need your agreement before I can answer you.\n\n'
      "If you agree, I'll send your messages and the profile details I need to "
      'answer you to a third-party AI service. It writes my replies.\n\n'
      'Your password and verification codes never go to the AI.\n\n'
      'Reply "I agree" to continue, or "I don\'t agree". If you don\'t agree, I '
      'will stay silent until you turn me on in Settings.';

  /// Shown once after the welcome intro, with Agree / Don't agree buttons.
  /// Why: asked up front so it never interrupts a later step such as the
  /// location confirmation. No greeting: the welcome beats already introduced
  /// the guide.
  static const String onboardingPrompt =
      'I need your agreement.\n\n'
      "If you agree, I'll send your messages and the profile details I need to "
      'answer you to a third-party AI service. It writes my replies.\n\n'
      'Your password and verification codes never go to the AI.\n\n'
      'Do you agree?';

  /// Registration is chat with the guide, so a refusal cannot continue it.
  static const String onboardingDeclined =
      "That's fine, I have not sent anything. I need your agreement to take "
      'your details in chat, so I cannot set up your account without it. If you '
      'change your mind, tap "I agree".';

  static const String agreed =
      'Thank you, I am on now. Ask me anything.';

  static const String declined =
      'The $aiConsentCompanionName is off, so I will not reply. You can turn it '
      'on in Settings, under AI guide.';

  static const String unclear =
      'Please reply "I agree" or "I don\'t agree", so I know what you choose.';

  static const String consentNotConfirmed =
      'I could not confirm your permission, so I have not answered. Please '
      'reply "I agree" again.';
}

const _agreePhrases = <String>{
  'i agree',
  'agree',
  'yes',
  'yes i agree',
  'i consent',
  'consent',
  'i accept',
  'accept',
  'ok',
  'okay',
  'yes i consent',
};

/// Phrases that refuse consent. Checked before [_agreePhrases] because "i
/// dont agree" contains "agree".
const _declinePhrases = <String>[
  'not agree',
  'dont agree',
  'disagree',
  'decline',
  'refuse',
  'no thanks',
  'no thank you',
];

/// Reads a typed reply to the consent prompt.
///
/// Apostrophes are dropped so "don't" and "dont" match the same phrase. Anything
/// that is not clearly a yes or a no is [AiConsentReply.unclear], and the guide
/// asks again rather than guessing.
AiConsentReply classifyAiConsentReply(String raw) {
  final normalized = raw
      .toLowerCase()
      .replaceAll('\u2019', '')
      .replaceAll("'", '')
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (normalized.isEmpty) return AiConsentReply.unclear;
  if (normalized == 'no' ||
      _declinePhrases.any(normalized.contains)) {
    return AiConsentReply.decline;
  }
  if (_agreePhrases.contains(normalized)) return AiConsentReply.agree;
  return AiConsentReply.unclear;
}

/// The member's standing decision for the current [aiConsentVersion].
enum AiConsentStatus { unknown, granted, declined }

/// What the client does with one incoming message, given the consent state.
enum AiConsentAction {
  /// Consent is on: send the message to the AI.
  answer,

  /// Member agreed to the prompt and had a question waiting: save consent,
  /// then answer that waiting question.
  acceptAndAnswerPending,

  /// Member agreed without a question waiting: save consent, confirm in chat.
  acceptOnly,

  /// Member refused: save the refusal and confirm in chat.
  declineAck,

  /// Member refused earlier and wrote again: stay silent, no AI call.
  declinedSilence,

  /// Reply was not a clear yes or no to the prompt: ask again.
  unclearAskAgain,

  /// Show the consent prompt. The message is held only if it was a question.
  promptMember,
}

/// Decides the step for one message. Pure, so the consent rules can be tested
/// without Firebase or storage.
///
/// Why: the prompt always comes first. A "yes" typed before the prompt was seen
/// must not count as consent, because the member never saw what they agreed to.
AiConsentAction nextAiConsentAction({
  required AiConsentStatus status,
  required bool hasPendingQuestion,
  required AiConsentReply reply,
}) {
  switch (status) {
    case AiConsentStatus.granted:
      return AiConsentAction.answer;
    case AiConsentStatus.declined:
      return reply == AiConsentReply.agree
          ? AiConsentAction.acceptOnly
          : AiConsentAction.declinedSilence;
    case AiConsentStatus.unknown:
      if (!hasPendingQuestion) return AiConsentAction.promptMember;
      return switch (reply) {
        AiConsentReply.agree => AiConsentAction.acceptAndAnswerPending,
        AiConsentReply.decline => AiConsentAction.declineAck,
        AiConsentReply.unclear => AiConsentAction.unclearAskAgain,
      };
  }
}
