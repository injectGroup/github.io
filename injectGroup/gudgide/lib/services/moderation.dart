/// Client-side keyword gates mirrored by Cloud Function `moderateMessage`.
class ModerationService {
  static final _contact = RegExp(
    r'(\+?\d{10,}|\w+@\w+\.\w+|whatsapp|telegram|dm me)',
    caseSensitive: false,
  );

  /// Soft PII / document asks — S4 nudge (may still send after acknowledgment).
  static final _softPii = RegExp(
    r'\b(passport\s*(number|no\.?)?|national\s*id|nin\b|ssn\b|'
    r'bank\s*(account|details|sort)|sort\s*code|routing\s*number|'
    r'home\s*address|date\s*of\s*birth|dob\b)\b',
    caseSensitive: false,
  );

  /// Upfront-payment / gift-card solicitation — caution before post.
  static final _solicitation = RegExp(
    r'\b(send\s+me\s+money|wire\s+transfer|gift\s*cards?|'
    r'upfront\s+(fee|payment)|pay\s+(me|upfront)|western\s*union|'
    r'moneygram)\b',
    caseSensitive: false,
  );

  static bool looksLikeContactExfil(String text) => _contact.hasMatch(text);

  static bool looksLikeSoftPii(String text) => _softPii.hasMatch(text);

  static bool looksLikeSolicitation(String text) => _solicitation.hasMatch(text);

  static bool looksLikePersonalAdvice(String text) {
    return RegExp(
      r'\b(my case|should i apply|will i get|refusal|legal advice)\b',
      caseSensitive: false,
    ).hasMatch(text);
  }

  /// Mentorship / paid-guide / premium service offers in community chat.
  static bool looksLikeMentorshipOffer(String text) {
    return RegExp(
      r'\b(mentor(ship)?|i can guide you|paid guidance|premium service|'
      r'book (a )?session with me|dm for help|i help with visas? for (a )?fee)\b',
      caseSensitive: false,
    ).hasMatch(text);
  }

  /// Pre-send caution gate. Null means the draft may send without a warning.
  ///
  /// Why: members should see the rules and risk of review / strikes / chat ban
  /// before a hard block or a soft-risk post. Contact stays blocked after
  /// acknowledgment; soft PII and solicitation may send as a red bubble.
  static MessageCaution? assessSendCaution(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    if (looksLikeContactExfil(trimmed)) {
      return MessageCaution.contact;
    }
    if (looksLikeSolicitation(trimmed)) {
      return MessageCaution.solicitation;
    }
    if (looksLikeSoftPii(trimmed)) {
      return MessageCaution.softPii;
    }
    if (looksLikeMentorshipOffer(trimmed)) {
      return MessageCaution.mentorship;
    }
    return null;
  }
}

/// Why a draft tripped the pre-send caution gate.
enum MessageCautionKind {
  contact,
  softPii,
  solicitation,
  mentorship,
}

/// Copy + policy for [MessageCautionSheet].
class MessageCaution {
  const MessageCaution({
    required this.kind,
    required this.title,
    required this.summary,
    required this.ruleBullets,
    required this.blocksAfterAcknowledge,
    required this.marksRedBubble,
  });

  final MessageCautionKind kind;
  final String title;
  final String summary;
  final List<String> ruleBullets;

  /// True when Send anyway still cannot post (hard R1 / mentorship lock).
  final bool blocksAfterAcknowledge;

  /// True when an allowed send should render as a red caution bubble.
  final bool marksRedBubble;

  static const contact = MessageCaution(
    kind: MessageCautionKind.contact,
    title: 'This may get you reviewed or banned',
    summary:
        'Your draft looks like it shares contact details or asks to leave '
        'gudgide. That can trigger an automatic strike and a chat ban after '
        'three strikes. Edit the message before sending.',
    ruleBullets: [
      'Do not share phone numbers, emails, WhatsApp or Telegram.',
      'Do not take the conversation outside the community.',
      'We cannot protect you if you move off gudgide.',
    ],
    blocksAfterAcknowledge: true,
    marksRedBubble: false,
  );

  static const softPii = MessageCaution(
    kind: MessageCautionKind.softPii,
    title: 'Personal details can lead to a review',
    summary:
        'Your draft looks like it asks for or shares sensitive personal '
        'details. Sending it may be reviewed by the team and can lead to '
        'strikes if it breaches the rules.',
    ruleBullets: [
      'Do not share passport, ID, bank or home address details.',
      'Do not share other people’s personal data.',
      'Use Report if someone asks you for sensitive documents.',
    ],
    blocksAfterAcknowledge: false,
    marksRedBubble: true,
  );

  static const solicitation = MessageCaution(
    kind: MessageCautionKind.solicitation,
    title: 'This may look like a scam or payment ask',
    summary:
        'Your draft looks like a request for money or payment. Scam and '
        'upfront-payment posts are against the community rules and can lead '
        'to review, strikes or a chat ban.',
    ruleBullets: [
      'No scams or upfront-payment requests.',
      'Never send money or documents to someone you met here.',
      'Member posts are not guarantees — check official sources.',
    ],
    blocksAfterAcknowledge: false,
    marksRedBubble: true,
  );

  static const mentorship = MessageCaution(
    kind: MessageCautionKind.mentorship,
    title: 'Paid offers are restricted',
    summary:
        'Your draft looks like a mentorship or paid-guidance offer. Those '
        'posts are not allowed in community chat right now and can be '
        'flagged for review.',
    ruleBullets: [
      'No paid offers, mentorship offers or guaranteed outcomes.',
      'Share your own experience, not guarantees.',
      'Be respectful — no spam or unauthorised promotion.',
    ],
    blocksAfterAcknowledge: true,
    marksRedBubble: false,
  );
}
