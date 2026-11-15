import 'dart:math' as math;

/// Client-side tone for companion lip + eye expressions.
enum BotMood { neutral, happy, sad, concern, shock }

/// Keyword tone gate — mirrors [ModerationService] style; swap for a model later.
abstract final class BotSentiment {
  static final _positive = RegExp(
    r'\b('
    r'thank(?:s| you)?|appreciate|grateful|great|awesome|amazing|wonderful|'
    r'love|happy|glad|excited|perfect|excellent|good\s+news|yay|yes!|'
    r'success|helpful|brilliant|fantastic|cheers'
    r')\b',
    caseSensitive: false,
  );

  static final _negative = RegExp(
    r'\b('
    r'sad|angry|upset|hate|scared|afraid|worried|anxious|frustrated|'
    r'terrible|awful|horrible|fail(?:ed|ure)?|lonely|hurt|cry(?:ing)?|'
    r'unfair|hopeless|depress(?:ed|ing)?|warning|under\s+18'
    r')\b',
    caseSensitive: false,
  );

  /// Painful / adversarial hits → squint + tight mouth (not soft sadness).
  static final _concern = RegExp(
    r'\b('
    r'reject(?:ed|ion)?|refused|scam(?:med)?|fraud|evict(?:ed|ion)?|'
    r'ban(?:ned)?|not\s+allowed|can.?t\s+continue|deport(?:ed|ation)?|'
    r'refuse[sd]?|denied|painful|hurt\s+badly'
    r')\b',
    caseSensitive: false,
  );

  /// Sudden / high-impact hits → open mouth + wide eyes.
  static final _shock = RegExp(
    r'\b('
    r'shock(?:ed|ing)?|surpris(?:e|ed|ing)|unbelievabl[ey]|can.?t\s+believe|'
    r'wow|whoa|sudden(?:ly)?|unexpected|visa\s+approv(?:ed|al)|'
    r'approv(?:ed|al)\b|granted|out\s+of\s+nowhere'
    r')\b',
    caseSensitive: false,
  );

  static BotMood fromText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return BotMood.neutral;

    final hasShock = _shock.hasMatch(trimmed);
    final hasConcern = _concern.hasMatch(trimmed);
    final hasPos = _positive.hasMatch(trimmed);
    final hasNeg = _negative.hasMatch(trimmed);

    // Why: extreme expressions win over soft happy/sad when keywords fire.
    if (hasShock || hasConcern) {
      final lastShock = _shock.allMatches(trimmed).lastOrNull?.start ?? -1;
      final lastConcern = _concern.allMatches(trimmed).lastOrNull?.start ?? -1;
      final lastPos = _positive.allMatches(trimmed).lastOrNull?.start ?? -1;
      final lastNeg = _negative.allMatches(trimmed).lastOrNull?.start ?? -1;
      final lastExtreme = math.max(lastShock, lastConcern);
      final lastSoft = math.max(lastPos, lastNeg);
      if (lastExtreme >= lastSoft) {
        if (lastShock >= lastConcern) return BotMood.shock;
        return BotMood.concern;
      }
    }

    if (hasPos && !hasNeg) return BotMood.happy;
    if (hasNeg && !hasPos) return BotMood.sad;
    if (hasPos && hasNeg) {
      // Why: mixed soft copy — prefer the last signal in the message.
      final lastPos = _positive.allMatches(trimmed).lastOrNull?.start ?? -1;
      final lastNeg = _negative.allMatches(trimmed).lastOrNull?.start ?? -1;
      return lastNeg > lastPos ? BotMood.sad : BotMood.happy;
    }
    return BotMood.neutral;
  }
}
