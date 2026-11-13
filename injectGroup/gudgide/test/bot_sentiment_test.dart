import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/bot_sentiment.dart';

void main() {
  group('BotSentiment', () {
    test('defaults to neutral', () {
      expect(BotSentiment.fromText(''), BotMood.neutral);
      expect(BotSentiment.fromText('Where is the VFS centre?'), BotMood.neutral);
    });

    test('maps positive communication to happy', () {
      expect(BotSentiment.fromText('Thank you so much!'), BotMood.happy);
      expect(BotSentiment.fromText('This is great news'), BotMood.happy);
    });

    test('maps negative communication to sad', () {
      expect(BotSentiment.fromText('I feel so worried and scared'), BotMood.sad);
      expect(BotSentiment.fromText('Application was rejected'), BotMood.sad);
      expect(BotSentiment.fromText('I am under 18'), BotMood.sad);
    });

    test('uses the later signal when mixed', () {
      expect(
        BotSentiment.fromText('I was worried but now I am happy'),
        BotMood.happy,
      );
      expect(
        BotSentiment.fromText('Thanks, but I am still frustrated'),
        BotMood.sad,
      );
    });
  });
}
