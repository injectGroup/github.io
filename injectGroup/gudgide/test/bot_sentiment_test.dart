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

    test('maps soft negative communication to sad', () {
      expect(BotSentiment.fromText('I feel so worried and scared'), BotMood.sad);
      expect(BotSentiment.fromText('I am under 18'), BotMood.sad);
    });

    test('maps painful keywords to concern (wince)', () {
      expect(BotSentiment.fromText('Application was rejected'), BotMood.concern);
      expect(BotSentiment.fromText('I think this is a scam'), BotMood.concern);
      expect(BotSentiment.fromText('We were evicted last week'), BotMood.concern);
    });

    test('maps high-impact keywords to shock', () {
      expect(BotSentiment.fromText('My visa was approved today'), BotMood.shock);
      expect(BotSentiment.fromText("I can't believe this happened"), BotMood.shock);
      expect(BotSentiment.fromText('What a sudden surprise'), BotMood.shock);
    });

    test('uses the later signal when mixed soft moods', () {
      expect(
        BotSentiment.fromText('I was worried but now I am happy'),
        BotMood.happy,
      );
      expect(
        BotSentiment.fromText('Thanks, but I am still frustrated'),
        BotMood.sad,
      );
    });

    test('prefers later extreme over soft mood', () {
      expect(
        BotSentiment.fromText('Thanks, but then I was scammed'),
        BotMood.concern,
      );
      expect(
        BotSentiment.fromText('I was worried then my visa was approved'),
        BotMood.shock,
      );
    });
  });
}
