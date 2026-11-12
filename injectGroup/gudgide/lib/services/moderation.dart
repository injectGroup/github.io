/// Client-side keyword gates mirrored by Cloud Function `moderateMessage`.
class ModerationService {
  static final _contact = RegExp(
    r'(\+?\d{10,}|\w+@\w+\.\w+|whatsapp|telegram|dm me)',
    caseSensitive: false,
  );

  static bool looksLikeContactExfil(String text) => _contact.hasMatch(text);

  static bool looksLikePersonalAdvice(String text) {
    return RegExp(
      r'\b(my case|should i apply|will i get|refusal|legal advice)\b',
      caseSensitive: false,
    ).hasMatch(text);
  }
}
