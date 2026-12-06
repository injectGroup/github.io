import 'package:material_ui/material_ui.dart';
import 'package:gudgide/services/bot_sentiment.dart';

/// Shared AI face presence: latest tap gaze + communication mood.
///
/// Why: bots across launch/onboarding/chat should look toward the same finger
/// tap and share one mood from the latest user/AI communication.
class BotPresence extends ChangeNotifier {
  Offset? pointerGlobal;
  BotMood mood = BotMood.neutral;

  void lookAtGlobal(Offset global) {
    // Why: pointer move fires often — skip sub-pixel noise so avatars
    // don't rebuild every frame for no visible change.
    final prev = pointerGlobal;
    if (prev != null && (prev - global).distance < 2.5) return;
    pointerGlobal = global;
    notifyListeners();
  }

  void setMood(BotMood value) {
    if (mood == value) return;
    mood = value;
    notifyListeners();
  }

  void setMoodFromText(String text) => setMood(BotSentiment.fromText(text));

  void resetMood() => setMood(BotMood.neutral);

  static BotPresence of(BuildContext context) => BotPresenceScope.of(context);

  static BotPresence? maybeOf(BuildContext context) =>
      BotPresenceScope.maybeOf(context);
}

/// Provides [BotPresence] down the tree (created once in [GudGideApp]).
class BotPresenceScope extends InheritedNotifier<BotPresence> {
  const BotPresenceScope({
    super.key,
    required BotPresence presence,
    required super.child,
  }) : super(notifier: presence);

  static BotPresence of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<BotPresenceScope>();
    assert(scope != null, 'BotPresenceScope missing above $context');
    return scope!.notifier!;
  }

  static BotPresence? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<BotPresenceScope>()
        ?.notifier;
  }
}
