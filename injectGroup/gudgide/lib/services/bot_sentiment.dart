/// Simple client-side tone for companion lip expressions.
enum BotMood { neutral, happy, sad }

/// Keyword tone gate — mirrors [ModerationService] style; swap for a model later.
abstract final class BotSentiment {
  static final _positive = RegExp(
    r'\b('
    r'thank(?:s| you)?|appreciate|grateful|great|awesome|amazing|wonderful|'
    r'love|happy|glad|excited|perfect|excellent|good\s+news|yay|yes!|'
    r'success|approved|helpful|brilliant|fantastic|cheers'
    r')\b',
    caseSensitive: false,
  );

  static final _negative = RegExp(
    r'\b('
    r'sad|angry|upset|hate|scared|afraid|worried|anxious|frustrated|'
    r'terrible|awful|horrible|fail(?:ed|ure)?|reject(?:ed|ion)?|refused|'
    r'lonely|hurt|cry(?:ing)?|unfair|hopeless|depress(?:ed|ing)?|'
    r'ban(?:ned)?|warning|not\s+allowed|can.?t\s+continue|under\s+18'
    r')\b',
    caseSensitive: false,
  );

  static BotMood fromText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return BotMood.neutral;
    final hasPos = _positive.hasMatch(trimmed);
    final hasNeg = _negative.hasMatch(trimmed);
    if (hasPos && !hasNeg) return BotMood.happy;
    if (hasNeg && !hasPos) return BotMood.sad;
    if (hasPos && hasNeg) {
      // Why: mixed copy — prefer the last signal in the message.
      final lastPos = _positive.allMatches(trimmed).lastOrNull?.start ?? -1;
      final lastNeg = _negative.allMatches(trimmed).lastOrNull?.start ?? -1;
      return lastNeg > lastPos ? BotMood.sad : BotMood.happy;
    }
    return BotMood.neutral;
  }
}
